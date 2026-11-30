// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// table-drag-source: a window that starts a real drag of the given file URLs
// (as text/x-moz-url, copy only) when the left button is dragged on it, as a file
// manager does. Tests only. Usage: table-drag-source <url> [<url>...]
//   --copy <url>...      puts the URLs on the clipboard once the window has focus;
//   --has-clipboard <url> waits (up to 15 s) until the system clipboard, read the
//                        way plasmashell reads it (KSystemClipboard, KWin's data
//                        control), offers <url>; exit status 0 if it does, 1 if not.

#include <QClipboard>
#include <QDrag>
#include <QTimer>
#include <QGuiApplication>
#include <QMimeData>
#include <QMouseEvent>
#include <QPainter>
#include <QRasterWindow>
#include <QUrl>

#include <KSystemClipboard>

#include <cstdio>
#include <cstdlib>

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
    QStringList args = app.arguments().mid(1);
    if (args.size() == 2 && args.first() == QStringLiteral("--has-clipboard")) {
        const QUrl want(args.at(1));
        auto *clipboard = KSystemClipboard::instance();
        const auto check = [&] {
            const QMimeData *data = clipboard->mimeData(QClipboard::Clipboard);
            if (data && data->urls().contains(want)) {
                std::printf("table-drag-source: the clipboard holds %s\n", qPrintable(want.toString()));
                std::fflush(stdout);
                // Not app.exit(): tearing down KSystemClipboard's data control
                // connection can hang; a test tool has nothing to clean up.
                std::_Exit(0);
            }
        };
        QObject::connect(clipboard, &KSystemClipboard::changed, &app, check);
        QTimer poll;
        QObject::connect(&poll, &QTimer::timeout, &app, check);
        poll.start(200);
        QTimer::singleShot(15000, &app, [] {
            std::printf("table-drag-source: the clipboard does not hold the URL\n");
            std::fflush(stdout);
            std::_Exit(1);
        });
        QTimer::singleShot(0, &app, check);
        return app.exec();
    }
    const bool copy = !args.isEmpty() && args.first() == QStringLiteral("--copy");
    if (copy) {
        args.removeFirst();
    }
    QList<QUrl> urls;
    for (const QString &arg : args) {
        urls << QUrl(arg);
    }
    Source window(urls);
    if (copy) {
        // The clipboard owner must stay alive while the Table pastes.
        window.resize(300, 200);
        // Once: a new selection on every focus gain would replace the
        // clipboard's offer while the Table reads it.
        QObject::connect(&app, &QGuiApplication::focusWindowChanged, &app, [&urls](QWindow *focus) {
            static bool done = false;
            if (focus && !done) {
                done = true;
                auto *mime = new QMimeData;
                mime->setUrls(urls);
                QGuiApplication::clipboard()->setMimeData(mime);
                std::printf("table-drag-source: on the clipboard\n");
                std::fflush(stdout);
            }
        });
    }
    window.show();
    return app.exec();
}
