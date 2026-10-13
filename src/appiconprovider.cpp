#include "appiconprovider.h"
#include "appwindows.h"

#include <QUrl>

#include <objbase.h>

AppIconProvider::AppIconProvider()
    : QQuickImageProvider(QQuickImageProvider::Image, ForceAsynchronousImageLoading)
{
}

QImage AppIconProvider::requestImage(const QString &id, QSize *size, const QSize &requestedSize)
{
    const int px = requestedSize.isValid() ? qMax(requestedSize.width(), requestedSize.height()) : 64;

    // Chamado numa thread de carregamento do Qt, que não inicializou COM.
    const HRESULT com = CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);
    // "app/<item de shell:AppsFolder>" (pesquisa) ou "<hwnd>" (janelas abertas)
    QImage img = id.startsWith(QLatin1StringView("app/"))
                     ? appwin::appsFolderIcon(QUrl::fromPercentEncoding(id.mid(4).toLatin1()), px)
                     : appwin::icon(reinterpret_cast<HWND>(id.toULongLong()), px);
    if (SUCCEEDED(com))
        CoUninitialize();

    if (size)
        *size = img.size();
    return img;
}
