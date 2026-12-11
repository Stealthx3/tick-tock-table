// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later

#include "tablecard.h"

#include "tablelog.h"

#include <KFileUtils>
#include <KLocalizedString>
#include <KIO/DropJob>
#include <KIO/MkdirJob>
#include <KIO/Paste>
#include <KIO/PasteJob>
#include <KIO/StoredTransferJob>
#include <KSystemClipboard>
#include <KJobWindows>

#include <QClipboard>
#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDebug>
#include <QDir>
#include <QFileInfo>
#include <QDropEvent>
#include <QMimeData>
#include <QStandardPaths>
#include <QWindow>

QUrl TableCard::folder() const
{
    const QString path = QStandardPaths::writableLocation(QStandardPaths::DesktopLocation);
    QDir().mkpath(path);
    return QUrl::fromLocalFile(path);
}

QStringList TableCard::filesToLand(const QStringList &urls) const
{
    const QString desktop = QDir(folder().toLocalFile()).canonicalPath();
    QStringList out;
    for (const QString &u : urls) {
        const QUrl url(u);
        if (!url.isLocalFile()) {
            continue;
        }
        const QString dir = QFileInfo(url.toLocalFile()).absoluteDir().canonicalPath();
        if (dir != desktop) {
            out << url.toString();
        }
    }
    return out;
}

bool TableCard::land(const QStringList &urls, int possibleActions, int proposedAction, int modifiers, const QPointF &globalPos, QObject *window)
{
    const QStringList files = filesToLand(urls);
    if (files.isEmpty()) {
        return false;
    }
    QList<QUrl> list;
    for (const QString &f : files) {
        list << QUrl(f);
    }
    // KIO reads the drop from a QDropEvent, as the folder view hands it over.
    auto *mime = new QMimeData;
    mime->setUrls(list);
    QDropEvent event(globalPos,
                     Qt::DropActions(possibleActions ? possibleActions : int(Qt::CopyAction)),
                     mime,
                     Qt::NoButton,
                     Qt::KeyboardModifiers(modifiers));
    event.setDropAction(Qt::DropAction(proposedAction ? proposedAction : int(Qt::CopyAction)));
    // KIO shows its menu itself, as for a drop on the folder view.
    KIO::DropJob *job = KIO::drop(&event, folder(), KIO::DropJobDefaultFlags);
    mime->setParent(job);
    if (auto *w = qobject_cast<QWindow *>(window)) {
        KJobWindows::setWindow(job, w);
    }
    connect(job, &KIO::DropJob::popupMenuAboutToShow, job, [] {
        qCInfo(lcTable) << "tick-tock-table: KIO asks Move, Copy or Link";
    });
    connect(job, &KIO::DropJob::itemCreated, this, &TableCard::landed);
    connect(job, &KJob::result, this, [this](KJob *j) {
        qCInfo(lcTable) << "tick-tock-table: the drop job ended:" << (j->error() ? j->errorString() : QStringLiteral("done"));
        Q_EMIT finished(j->error() == 0, j->errorString());
    });
    return true;
}

QUrl TableCard::freeName(const QString &name)
{
    // `name` in the folder, or the name KDE suggests next to it when it is
    // taken, on disk or by a New still being created: two quick News get
    // two names, not the same one twice (audit C-03).
    const QUrl dir = folder();
    QString candidate = name;
    for (int i = 0; i < 1000 && (QFileInfo::exists(dir.toLocalFile() + QLatin1Char('/') + candidate) || m_creating.contains(candidate)); ++i) {
        candidate = KFileUtils::suggestName(dir, candidate);
    }
    m_creating.insert(candidate);
    return QUrl::fromLocalFile(dir.toLocalFile() + QLatin1Char('/') + candidate);
}

bool TableCard::canPaste() const
{
    const QMimeData *data = KSystemClipboard::instance()->mimeData(QClipboard::Clipboard);
    return data && KIO::canPasteMimeData(data);
}

bool TableCard::paste(QObject *window)
{
    const QMimeData *data = KSystemClipboard::instance()->mimeData(QClipboard::Clipboard);
    if (!data || !KIO::canPasteMimeData(data)) {
        return false;
    }
    // A copy that lives as long as the job: the clipboard's own data can go
    // away (a new selection) while KIO still reads it.
    auto *copy = new QMimeData;
    for (const QString &format : data->formats()) {
        copy->setData(format, data->data(format));
    }
    qCInfo(lcTable) << "tick-tock-table: pasting" << copy->urls() << "formats" << copy->formats();
    KIO::PasteJob *job = KIO::paste(copy, folder());
    copy->setParent(job);
    if (auto *w = qobject_cast<QWindow *>(window)) {
        KJobWindows::setWindow(job, w);
    }
    connect(job, &KIO::PasteJob::itemCreated, this, &TableCard::landed);
    connect(job, &KJob::result, this, [this](KJob *j) {
        // The code too: some (a cancel) come with no text.
        Q_EMIT finished(j->error() == 0, j->error() ? j->errorString() + QStringLiteral(" (KIO error %1)").arg(j->error()) : QString());
    });
    return true;
}

bool TableCard::createFolder()
{
    const QUrl url = freeName(i18nc("the name of a new folder on the Table", "New Folder")); // PLACEHOLDER name (no document names it)
    KIO::MkdirJob *job = KIO::mkdir(url);
    connect(job, &KJob::result, this, [this, url](KJob *j) {
        m_creating.remove(url.fileName());
        if (!j->error()) {
            Q_EMIT landed(url);
        }
        Q_EMIT finished(j->error() == 0, j->errorString());
    });
    return true;
}

bool TableCard::createFile()
{
    const QUrl url = freeName(i18nc("the name of a new text file on the Table, without its .txt", "New File") + QStringLiteral(".txt")); // PLACEHOLDER name
    KIO::StoredTransferJob *job = KIO::storedPut(QByteArray(), url, -1, KIO::HideProgressInfo);
    connect(job, &KJob::result, this, [this, url](KJob *j) {
        m_creating.remove(url.fileName());
        if (!j->error()) {
            Q_EMIT landed(url);
        }
        Q_EMIT finished(j->error() == 0, j->errorString());
    });
    return true;
}

QString TableCard::localUrl(const QString &url) const
{
    const QUrl u(url);
    if (u.scheme() != QLatin1String("desktop")) {
        return url;
    }
    QString path = u.path();
    while (path.startsWith(QLatin1Char('/'))) {
        path.remove(0, 1);
    }
    return QUrl::fromLocalFile(QDir(folder().toLocalFile()).filePath(path)).toString();
}

namespace
{
const QString ContextPies = QStringLiteral("org.ticktock.ContextPies");
// A context pies that owns its name but does not answer: give up while the
// user is still near the click, not after D-Bus's default 25 s (a first
// call on a slow machine takes more than 1.5 s: Ubuntu CI).
constexpr int ContextPiesTimeoutMs = 5000;
}

bool TableCard::showFileActions(const QStringList &urls, const QRectF &globalRect)
{
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (urls.isEmpty() || !bus.interface() || !bus.interface()->isServiceRegistered(ContextPies)) {
        return false;
    }
    const QRect r = globalRect.toRect();
    QDBusMessage call = QDBusMessage::createMethodCall(ContextPies, QStringLiteral("/ContextPies"), ContextPies, QStringLiteral("ShowFileActionsAround"));
    call << urls << r.x() << r.y() << r.width() << r.height();
    auto *watcher = new QDBusPendingCallWatcher(bus.asyncCall(call, ContextPiesTimeoutMs), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, urls, r](QDBusPendingCallWatcher *w) {
        const QDBusPendingReply<bool> reply = *w;
        w->deleteLater();
        if (reply.isError() && reply.error().type() == QDBusError::UnknownMethod) {
            // A context pies from before the ring: the pie at the middle.
            showFileActionsAt(urls, r.center());
        } else if (reply.isError()) {
            Q_EMIT filePieShown(false, reply.error().message());
        } else {
            Q_EMIT filePieShown(reply.value(), QStringLiteral("around"));
        }
    });
    return true;
}

void TableCard::showFileActionsAt(const QStringList &urls, const QPoint &globalPos)
{
    QDBusMessage call = QDBusMessage::createMethodCall(ContextPies, QStringLiteral("/ContextPies"), ContextPies, QStringLiteral("ShowFileActions"));
    call << urls << globalPos.x() << globalPos.y();
    auto *watcher = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(call, ContextPiesTimeoutMs), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this](QDBusPendingCallWatcher *w) {
        const QDBusPendingReply<bool> reply = *w;
        w->deleteLater();
        if (reply.isError()) {
            Q_EMIT filePieShown(false, reply.error().message());
        } else {
            Q_EMIT filePieShown(reply.value(), QStringLiteral("at the middle"));
        }
    });
}

#include "moc_tablecard.cpp"
