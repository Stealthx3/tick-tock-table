// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// table-drag-source: a window that starts a real drag of the given file URLs
// (as text/x-moz-url, copy only) when the left button is dragged on it, as a file
// manager does. Tests only. Usage: table-drag-source <url> [<url>...]

#include <QDrag>
#include <QGuiApplication>
#include <QMimeData>
#include <QMouseEvent>
#include <QPainter>
#include <QRasterWindow>
#include <QUrl>

#include <cstdio>

class Source : public QRasterWindow
{
public:
    explicit Source(QList<QUrl> urls)
        : m_urls(std::move(urls))
    {
        resize(1280, 560);
        setTitle(QStringLiteral("tick-tock drag source"));
    }

protected:
    void paintEvent(QPaintEvent *) override
    {
        QPainter(this).fillRect(QRect(QPoint(0, 0), size()), QColor(0x33, 0x33, 0x44));
    }
    void mousePressEvent(QMouseEvent *event) override
    {
        m_press = event->position();
        m_pressed = true;
    }
    void mouseReleaseEvent(QMouseEvent *) override
    {
        m_pressed = false;
    }
    void mouseMoveEvent(QMouseEvent *event) override
    {
        if (!m_pressed || (event->position() - m_press).manhattanLength() < 10) {
            return;
        }
        m_pressed = false;
        auto *drag = new QDrag(this);
        // As text/x-moz-url (UTF-16 "URL\ntitle" pairs), which Qt Wayland turns
        // into text/uri-list for the receiver. With setUrls, Qt also offers a
        // portal file transfer and the receiver reads the files through the
        // document portal, which needs fuse; the test container has none.
        QString moz;
        for (const QUrl &url : m_urls) {
            moz += url.toString() + QLatin1Char('\n') + url.fileName() + QLatin1Char('\n');
        }
        auto *mime = new QMimeData;
        mime->setData(QStringLiteral("text/x-moz-url"), QByteArray(reinterpret_cast<const char *>(moz.utf16()), moz.size() * 2));
        drag->setMimeData(mime);
        const Qt::DropAction action = drag->exec(Qt::CopyAction, Qt::CopyAction);
        std::printf("table-drag-source: drag finished, action %d\n", int(action));
        std::fflush(stdout);
    }

private:
    QList<QUrl> m_urls;
    QPointF m_press;
    bool m_pressed = false;
};

int main(int argc, char **argv)
{
    QGuiApplication app(argc, argv);
    QList<QUrl> urls;
    for (const QString &arg : app.arguments().mid(1)) {
        urls << QUrl(arg);
    }
    Source window(urls);
    window.show();
    return app.exec();
}
