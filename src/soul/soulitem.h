// A alma ao vivo em Qt Quick (porte do SoulAvatarWidget do zip para RHI): já formada,
// desenhada pela GPU em quads instanciados, sobre fundo transparente.
//
//   SoulItem { state: "thinking"; level: 0.4; running: island.open; quality: "tiny" }
//
// O item guarda a lógica (partículas, cor, ritmo, toque) e só pede quadros (30 fps)
// enquanto `running` e visível; parado, não há timer nem render.
#pragma once

#include "soul_swarm.h"
#include "soul_tint.h"
#include "soul_touch.h"

#include <QElapsedTimer>
#include <QQuickRhiItem>
#include <QTimer>
#include <QtQml/qqmlregistration.h>

#include <atomic>
#include <memory>
#include <vector>

class SoulRenderer;

// O que um quadro precisa: o layout do UBO `buf` de shaders/soul.vert (std140).
struct SoulUniforms {
    float time, fire, flare, level;
    float hot[4], mid[4], cool[4], hotWas[4], midWas[4], coolWas[4];
    float shift, yMid, view[2];
    float px, density, viewport[2];
    float ySign, pad[3];
    float trail[8][4];
};
static_assert(sizeof(SoulUniforms) == 288);

class SoulItem : public QQuickRhiItem {
    Q_OBJECT
    QML_ELEMENT
    // `state` esconde o do QQuickItem (os States do QML não servem a este item).
    Q_PROPERTY(QString state READ soulState WRITE setSoulState NOTIFY stateChanged)
    Q_PROPERTY(qreal level READ level WRITE setLevel NOTIFY levelChanged)
    Q_PROPERTY(qreal pace READ pace WRITE setPace NOTIFY paceChanged)
    Q_PROPERTY(bool interactive READ interactive WRITE setInteractive NOTIFY interactiveChanged)
    Q_PROPERTY(bool running READ running WRITE setRunning NOTIFY runningChanged)
    Q_PROPERTY(QString quality READ quality WRITE setQuality NOTIFY qualityChanged)
    Q_PROPERTY(int framesRendered READ framesRendered NOTIFY framesRenderedChanged)

public:
    explicit SoulItem(QQuickItem *parent = nullptr);

    QString soulState() const { return state_; }
    // Desconhecido: aviso com os estados que existem, e fica no atual.
    void setSoulState(const QString &name);
    qreal level() const { return voiceAim_; }
    void setLevel(qreal level);
    qreal pace() const { return pace_; }
    void setPace(qreal pace);
    bool interactive() const { return interactive_; }
    void setInteractive(bool on);
    bool running() const { return running_; }
    void setRunning(bool on);
    QString quality() const { return quality_; }
    void setQuality(const QString &name);
    int framesRendered() const { return frames_->load(); }

    Q_INVOKABLE void flare() { flare_ = 1; }

signals:
    void levelChanged();
    void paceChanged();
    void interactiveChanged();
    void runningChanged();
    void qualityChanged();
    void framesRenderedChanged();

protected:
    QQuickRhiItemRenderer *createRenderer() override;
    void itemChange(ItemChange change, const ItemChangeData &value) override;
    void geometryChange(const QRectF &newGeometry, const QRectF &oldGeometry) override;
    void hoverMoveEvent(QHoverEvent *event) override;
    void hoverLeaveEvent(QHoverEvent *event) override;

private:
    friend class SoulRenderer;
    void tick();
    void step(float dt);
    void updateTimer();
    void updateView();
    SoulUniforms uniforms() const;

    soul::AvatarStates states_ = soul::builtInStates();
    QString state_ = QStringLiteral("calm");
    QString quality_ = QStringLiteral("tiny");
    soul::Quality qualityLevel_ = soul::Quality::Tiny;
    // Partículas empacotadas (12 floats cada); o renderer recria o buffer quando muda.
    std::shared_ptr<const std::vector<float>> packed_;
    int count_ = 0;
    soul::Tint tint_;
    soul::Mood mood_;
    soul::Touch touch_;
    soul::View view_;
    float now_ = 0, fire_, flare_ = 0, level_ = 0, voice_ = 0, voiceAim_ = 0, pace_ = 1;
    bool interactive_ = false, running_ = true;
    QTimer timer_;
    QMetaObject::Connection windowVisible_;
    QElapsedTimer clock_;
    qint64 lastNs_ = -1;
    std::shared_ptr<std::atomic_int> frames_ = std::make_shared<std::atomic_int>(0);
    int framesSeen_ = 0;
};
