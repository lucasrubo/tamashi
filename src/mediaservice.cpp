#include "mediaservice.h"
#include "media.h"

#include <QCoreApplication>
#include <QFileInfo>
#include <QJSEngine>
#include <QPointer>

MediaService *MediaService::s_instance = nullptr;

namespace {

// AUMID -> nome legível: "Spotify.exe" -> "Spotify", "...!App" -> antes do "!".
QString appName(const QString &aumid)
{
    QString name = aumid.section(u'!', 0, 0).section(u'_', 0, 0);
    if (name.endsWith(QLatin1StringView(".exe"), Qt::CaseInsensitive))
        name.chop(4);
    name = QFileInfo(name).fileName();
    if (name.contains(u'.'))
        name = name.section(u'.', -1);
    return name;
}

} // namespace

MediaService::MediaService(QObject *parent)
    : QObject(parent)
{
    s_instance = this;
    QPointer<MediaService> self(this);
    media::start([self](const media::State &s) {
        QImage cover;
        if (!s.cover.empty())
            cover = QImage::fromData(s.cover.data(), int(s.cover.size()));
        QMetaObject::invokeMethod(QCoreApplication::instance(), [self, s, cover] {
            if (!self)
                return;
            self->m_available = s.hasSession;
            self->m_title = QString::fromStdWString(s.title);
            self->m_artist = QString::fromStdWString(s.artist);
            self->m_app = appName(QString::fromStdWString(s.app));
            self->m_playing = s.playing;
            self->m_canNext = s.canNext;
            self->m_canPrevious = s.canPrevious;
            self->m_durationMs = qreal(s.durationMs);
            self->m_positionMs = qreal(s.positionMs);
            self->m_positionAtMs = qreal(s.positionAtMs);
            if (s.coverRevision != self->m_coverRevision) {
                QMutexLocker lock(&self->m_coverLock);
                self->m_cover = cover;
                self->m_coverRevision = s.coverRevision;
            }
            emit self->changed();
        }, Qt::QueuedConnection);
    });
}

MediaService::~MediaService()
{
    media::stop();
    if (s_instance == this)
        s_instance = nullptr;
}

MediaService *MediaService::create(QQmlEngine *, QJSEngine *)
{
    QJSEngine::setObjectOwnership(s_instance, QJSEngine::CppOwnership);
    return s_instance;
}

QString MediaService::cover() const
{
    QMutexLocker lock(&m_coverLock);
    return m_cover.isNull() ? QString() : QStringLiteral("image://mediacover/%1").arg(m_coverRevision);
}

QImage MediaService::coverImage() const
{
    QMutexLocker lock(&m_coverLock);
    return m_cover;
}

void MediaService::playPause()
{
    media::send(media::PlayPause);
}

void MediaService::next()
{
    media::send(media::Next);
}

void MediaService::previous()
{
    media::send(media::Previous);
}
