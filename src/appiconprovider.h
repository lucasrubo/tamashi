#pragma once

#include <QQuickImageProvider>

// image://appicon/<hwnd> -> ícone do app dono da janela, em thread separada.
class AppIconProvider : public QQuickImageProvider
{
public:
    AppIconProvider();
    QImage requestImage(const QString &id, QSize *size, const QSize &requestedSize) override;
};
