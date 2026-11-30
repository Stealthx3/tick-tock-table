// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later

#include "tablecard.h"

#include <KIO/DropJob>
#include <KJobWindows>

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
        qInfo() << "tick-tock-table: KIO asks Move, Copy or Link";
    });
    connect(job, &KIO::DropJob::itemCreated, this, &TableCard::landed);
    connect(job, &KJob::result, this, [this](KJob *j) {
        qInfo() << "tick-tock-table: the drop job ended:" << (j->error() ? j->errorString() : QStringLiteral("done"));
        Q_EMIT finished(j->error() == 0, j->errorString());
    });
    return true;
}

#include "moc_tablecard.cpp"
