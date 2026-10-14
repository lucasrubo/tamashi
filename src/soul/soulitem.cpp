#include "soulitem.h"

#include "soul_constants.h"

#include <QFile>
#include <QHoverEvent>
#include <QQuickWindow>
#include <rhi/qrhi.h>
#include <rhi/qshader.h>

#include <algorithm>
#include <cmath>
#include <stdexcept>

namespace c = soul::constants;

namespace {

constexpr float kFlareFade = 1.4f;     // s para um flare apagar (avatar.js FLARE_FADE)
constexpr int kFloatsPerParticle = 12; // aRand, aMeta, aFly
constexpr float kCorners[] = {-1, -1, 1, -1, -1, 1, 1, 1}; // triangle strip

// Doze floats por partícula, intercalados como o buffer de instância lê.
std::shared_ptr<const std::vector<float>> pack(const soul::Swarm &swarm)
{
    auto packed = std::make_shared<std::vector<float>>(size_t(swarm.count) * kFloatsPerParticle);
    for (int i = 0; i < swarm.count; ++i) {
        float *p = packed->data() + size_t(i) * kFloatsPerParticle;
        std::copy_n(swarm.rand.data() + i * 4, 4, p);
        std::copy_n(swarm.meta.data() + i * 4, 4, p + 4);
        std::copy_n(swarm.fly.data() + i * 4, 4, p + 8);
    }
    return packed;
}

void put(float out[4], const soul::Rgb &c) { out[0] = c.r, out[1] = c.g, out[2] = c.b, out[3] = 1; }

QShader loadShader(const QString &name)
{
    QFile f(name);
    if (!f.open(QIODevice::ReadOnly)) {
        qWarning("SoulItem: shader %s não encontrado", qPrintable(name));
        return {};
    }
    return QShader::fromSerialized(f.readAll());
}

} // namespace

class SoulRenderer : public QQuickRhiItemRenderer {
protected:
    void initialize(QRhiCommandBuffer *) override
    {
        QRhi *r = rhi();
        // Outra QRhi (o item mudou de janela, ou grabToImage antes do show): tudo é refeito.
        if (r != rhi_) {
            pipeline_.reset();
            rpDesc_.reset();
            srb_.reset();
            ubuf_.reset();
            corners_.reset();
            instances_.reset();
            cornersUploaded_ = false;
            instancesDirty_ = true;
            rhi_ = r;
        }
        if (pipeline_ && renderTarget()->renderPassDescriptor()->isCompatible(rpDesc_.get()))
            return;
        if (!corners_) {
            corners_.reset(r->newBuffer(QRhiBuffer::Immutable, QRhiBuffer::VertexBuffer, sizeof(kCorners)));
            corners_->create();
            cornersUploaded_ = false;
            ubuf_.reset(r->newBuffer(QRhiBuffer::Dynamic, QRhiBuffer::UniformBuffer, sizeof(SoulUniforms)));
            ubuf_->create();
            srb_.reset(r->newShaderResourceBindings());
            srb_->setBindings({QRhiShaderResourceBinding::uniformBuffer(
                0, QRhiShaderResourceBinding::VertexStage, ubuf_.get())});
            srb_->create();
        }
        rpDesc_.reset(renderTarget()->renderPassDescriptor()->newCompatibleRenderPassDescriptor());
        pipeline_.reset(r->newGraphicsPipeline());
        pipeline_->setShaderStages({
            {QRhiShaderStage::Vertex, loadShader(QStringLiteral(":/shaders/soul.vert.qsb"))},
            {QRhiShaderStage::Fragment, loadShader(QStringLiteral(":/shaders/soul.frag.qsb"))},
        });
        QRhiVertexInputLayout layout;
        layout.setBindings({
            {2 * sizeof(float)},
            {kFloatsPerParticle * sizeof(float), QRhiVertexInputBinding::PerInstance},
        });
        layout.setAttributes({
            {0, 0, QRhiVertexInputAttribute::Float2, 0},
            {1, 1, QRhiVertexInputAttribute::Float4, 0},
            {1, 2, QRhiVertexInputAttribute::Float4, 4 * sizeof(float)},
            {1, 3, QRhiVertexInputAttribute::Float4, 8 * sizeof(float)},
        });
        pipeline_->setVertexInputLayout(layout);
        pipeline_->setTopology(QRhiGraphicsPipeline::TriangleStrip);
        // A luz soma, e a opacidade também: o shader já sai pré-multiplicado.
        QRhiGraphicsPipeline::TargetBlend blend;
        blend.enable = true;
        blend.srcColor = QRhiGraphicsPipeline::One;
        blend.dstColor = QRhiGraphicsPipeline::One;
        blend.srcAlpha = QRhiGraphicsPipeline::One;
        blend.dstAlpha = QRhiGraphicsPipeline::One;
        pipeline_->setTargetBlends({blend});
        pipeline_->setSampleCount(renderTarget()->sampleCount());
        pipeline_->setShaderResourceBindings(srb_.get());
        pipeline_->setRenderPassDescriptor(rpDesc_.get());
        if (!pipeline_->create())
            qWarning("SoulItem: o pipeline da alma não foi criado");
    }

    void synchronize(QQuickRhiItem *rhiItem) override
    {
        auto *item = static_cast<SoulItem *>(rhiItem);
        if (packed_ != item->packed_) {
            packed_ = item->packed_;
            count_ = item->count_;
            instancesDirty_ = true;
        }
        frames_ = item->frames_;
        uniforms_ = item->uniforms();
    }

    void render(QRhiCommandBuffer *cb) override
    {
        QRhi *r = rhi();
        QRhiResourceUpdateBatch *u = r->nextResourceUpdateBatch();
        if (!cornersUploaded_) {
            u->uploadStaticBuffer(corners_.get(), kCorners);
            cornersUploaded_ = true;
        }
        if (instancesDirty_ && packed_ && count_ > 0) {
            const quint32 bytes = quint32(packed_->size() * sizeof(float));
            instances_.reset(r->newBuffer(QRhiBuffer::Immutable, QRhiBuffer::VertexBuffer, bytes));
            instances_->create();
            u->uploadStaticBuffer(instances_.get(), packed_->data());
            instancesDirty_ = false;
        }
        const QSize size = renderTarget()->pixelSize();
        uniforms_.viewport[0] = float(size.width());
        uniforms_.viewport[1] = float(size.height());
        uniforms_.ySign = r->isYUpInNDC() ? 1.0f : -1.0f;
        u->updateDynamicBuffer(ubuf_.get(), 0, sizeof(SoulUniforms), &uniforms_);

        cb->beginPass(renderTarget(), QColor(0, 0, 0, 0), {1.0f, 0}, u);
        if (instances_ && count_ > 0) {
            cb->setGraphicsPipeline(pipeline_.get());
            cb->setViewport({0, 0, float(size.width()), float(size.height())});
            cb->setShaderResources();
            const QRhiCommandBuffer::VertexInput inputs[] = {{corners_.get(), 0}, {instances_.get(), 0}};
            cb->setVertexInput(0, 2, inputs);
            cb->draw(4, quint32(count_));
        }
        cb->endPass();
        if (frames_)
            frames_->fetch_add(1);
    }

private:
    std::unique_ptr<QRhiBuffer> corners_, instances_, ubuf_;
    std::unique_ptr<QRhiShaderResourceBindings> srb_;
    std::unique_ptr<QRhiRenderPassDescriptor> rpDesc_;
    std::unique_ptr<QRhiGraphicsPipeline> pipeline_;
    std::shared_ptr<const std::vector<float>> packed_;
    std::shared_ptr<std::atomic_int> frames_;
    QRhi *rhi_ = nullptr;
    SoulUniforms uniforms_{};
    int count_ = 0;
    bool instancesDirty_ = false, cornersUploaded_ = false;
};

SoulItem::SoulItem(QQuickItem *parent)
    : QQuickRhiItem(parent),
      tint_(soul::stateOf("calm", states_).palette),
      mood_(soul::stateOf("calm", states_)),
      fire_(c::kAssemblyEnd) // todas as partículas pousadas: o fogo aceso desde o 1º quadro
{
    setAlphaBlending(true);
    packed_ = pack(soul::buildAvatarSwarm(qualityLevel_));
    count_ = int(packed_->size() / kFloatsPerParticle);
    timer_.setInterval(33);
    timer_.setTimerType(Qt::PreciseTimer); // o grosso do Windows (15,6 ms) daria ~21 fps
    connect(&timer_, &QTimer::timeout, this, &SoulItem::tick);
    clock_.start();
}

QQuickRhiItemRenderer *SoulItem::createRenderer() { return new SoulRenderer; }

void SoulItem::setSoulState(const QString &name)
{
    if (name == state_)
        return;
    try {
        const soul::AvatarState &next = soul::stateOf(name.toStdString(), states_);
        tint_.pick(next.palette);
        mood_.aim(next);
        state_ = name;
        emit stateChanged(state_);
    } catch (const std::invalid_argument &err) {
        qWarning("SoulItem: %s", err.what());
    }
}

void SoulItem::setLevel(qreal level)
{
    const float aim = std::clamp(float(level), 0.0f, 1.0f);
    if (aim == voiceAim_)
        return;
    voiceAim_ = aim;
    emit levelChanged();
}

void SoulItem::setPace(qreal pace)
{
    const float p = std::max(0.0f, float(pace));
    if (p == pace_)
        return;
    pace_ = p;
    emit paceChanged();
}

void SoulItem::setInteractive(bool on)
{
    if (on == interactive_)
        return;
    interactive_ = on;
    setAcceptHoverEvents(on);
    emit interactiveChanged();
}

void SoulItem::setRunning(bool on)
{
    if (on == running_)
        return;
    running_ = on;
    updateTimer();
    emit runningChanged();
}

void SoulItem::setQuality(const QString &name)
{
    if (name == quality_)
        return;
    soul::Quality q;
    if (name == QLatin1String("tiny")) q = soul::Quality::Tiny;
    else if (name == QLatin1String("lite")) q = soul::Quality::Lite;
    else if (name == QLatin1String("full")) q = soul::Quality::Full;
    else {
        qWarning("SoulItem: qualidade \"%s\" desconhecida (tiny, lite, full)", qPrintable(name));
        return;
    }
    quality_ = name;
    qualityLevel_ = q;
    packed_ = pack(soul::buildAvatarSwarm(q));
    count_ = int(packed_->size() / kFloatsPerParticle);
    update();
    emit qualityChanged();
}

void SoulItem::itemChange(ItemChange change, const ItemChangeData &value)
{
    QQuickRhiItem::itemChange(change, value);
    if (change == ItemSceneChange) {
        // A janela escondida (ilha recolhida, minimizada) também para o render.
        disconnect(windowVisible_);
        if (value.window)
            windowVisible_ = connect(value.window, &QWindow::visibleChanged, this, &SoulItem::updateTimer);
    }
    if (change == ItemVisibleHasChanged || change == ItemSceneChange)
        updateTimer();
}

void SoulItem::geometryChange(const QRectF &newGeometry, const QRectF &oldGeometry)
{
    QQuickRhiItem::geometryChange(newGeometry, oldGeometry);
    updateView();
}

void SoulItem::hoverMoveEvent(QHoverEvent *event)
{
    touch_.move(float(event->position().x()), float(event->position().y()), view_);
    QQuickRhiItem::hoverMoveEvent(event);
}

void SoulItem::hoverLeaveEvent(QHoverEvent *event)
{
    touch_.reset();
    QQuickRhiItem::hoverLeaveEvent(event);
}

// 30 fps só quando alguém pode ver; ao voltar, o primeiro dt é 0 (o fogo não salta).
void SoulItem::updateTimer()
{
    const bool on = running_ && isVisible() && window() && window()->isVisible();
    if (on && !timer_.isActive()) {
        lastNs_ = -1;
        timer_.start();
        update();
    } else if (!on) {
        timer_.stop();
    }
}

// A alma cabe na caixa o maior que seu quadro deixa (resizeGL do zip / stage.js fitSoul).
void SoulItem::updateView()
{
    view_.width = float(std::max(width(), 1.0));
    view_.height = float(std::max(height(), 1.0));
    view_.pxPerUnit = std::min(view_.height / (c::kFrameTop - c::kFrameBottom), view_.width / c::kFrameMinWidth);
    view_.yMid = (c::kFrameTop + c::kFrameBottom) / 2;
}

void SoulItem::tick()
{
    const qint64 ns = clock_.nsecsElapsed();
    const float dt = lastNs_ < 0 ? 0.0f : std::min(0.1f, float(ns - lastNs_) / 1e9f);
    lastNs_ = ns;
    step(dt);
    const int frames = frames_->load();
    if (frames != framesSeen_) {
        framesSeen_ = frames;
        emit framesRenderedChanged();
    }
    update();
}

// Os relógios andam (avatar.js step): a voz sobe o fogo depressa e o deixa assentar devagar,
// e o fogo corre mais com o ritmo do estado, um flare e o nível.
void SoulItem::step(float dt)
{
    const soul::Drive drive = mood_.tick(dt);
    now_ += dt;
    flare_ *= std::exp(-dt / (kFlareFade / 3));
    voice_ += (voiceAim_ - voice_) * std::min(1.0f, dt * (voiceAim_ > voice_ ? 12.0f : 3.0f));
    level_ = std::min(1.0f, drive.energy + voice_);
    fire_ += dt * drive.pace * pace_ * (1 + 0.4f * flare_ + 0.3f * level_);
    tint_.tick(dt);
    touch_.tick(dt);
}

// Chamado do synchronize() (thread da GUI parada); viewport e ySign o renderer completa.
SoulUniforms SoulItem::uniforms() const
{
    SoulUniforms u{};
    u.time = now_;
    u.fire = fire_;
    u.flare = flare_;
    u.level = level_;
    put(u.hot, tint_.to().hot);
    put(u.mid, tint_.to().mid);
    put(u.cool, tint_.to().cool);
    put(u.hotWas, tint_.was().hot);
    put(u.midWas, tint_.was().mid);
    put(u.coolWas, tint_.was().cool);
    u.shift = tint_.since();
    u.yMid = view_.yMid;
    u.view[0] = 2 * view_.pxPerUnit / view_.width;
    u.view[1] = 2 * view_.pxPerUnit / view_.height;
    const qreal dpr = window() ? window()->effectiveDevicePixelRatio() : 1.0;
    u.px = view_.pxPerUnit * float(dpr);
    u.density = soul::densityOf(qualityLevel_);
    const auto trail = touch_.trail();
    for (int i = 0; i < c::kTrailN; ++i)
        std::copy_n(trail[i].data(), 4, u.trail[i]);
    return u;
}
