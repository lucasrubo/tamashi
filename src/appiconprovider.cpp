#include "appiconprovider.h"
#include "appwindows.h"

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
    // "app/<item de shell:AppsFolder>", "file/<caminho>" (pesquisa) ou "<hwnd>" (janelas)
    QImage img;
    auto decoded = [&id](qsizetype from) {
        return QString::fromUtf8(QByteArray::fromBase64(id.mid(from).toLatin1(), QByteArray::Base64UrlEncoding));
    };
    if (id.startsWith(QLatin1StringView("app/")))
        img = appwin::appsFolderIcon(decoded(4), px);
    else if (id.startsWith(QLatin1StringView("file/")))
        img = appwin::fileIcon(decoded(5), px);
    else
        img = appwin::icon(reinterpret_cast<HWND>(id.toULongLong()), px);
    if (SUCCEEDED(com))
        CoUninitialize();

    if (size)
        *size = img.size();
    return img;
}
