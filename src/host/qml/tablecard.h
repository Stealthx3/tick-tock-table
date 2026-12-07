// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The Table card (artbook rule 5.6): files live in a card, not on the
// wallpaper. The card is Plasma's folder view widget on ~/Desktop; this type
// lands files dropped on bare wallpaper there, through KIO's own drop job,
// the one the folder view uses (Move, Copy or Link as KIO decides or asks),
// and the Table pie's Paste, New folder and New file land there too.

#pragma once

#include <QObject>
#include <QPointF>
#include <QRectF>
#include <QSet>
#include <QStringList>
#include <QUrl>
#include <qqmlregistration.h>

class TableCard : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

public:
    using QObject::QObject;

    /// ~/Desktop (the XDG desktop folder), created if missing.
    Q_INVOKABLE QUrl folder() const;

    /// Of `urls`, the local files that are not already in the folder.
    Q_INVOKABLE QStringList filesToLand(const QStringList &urls) const;

    /// Drops `urls` into the folder as a drop with these actions and keyboard
    /// modifiers would: KIO moves, copies or links, or asks with its menu at
    /// `globalPos` on `window`'s screen. False when nothing is to land.
    Q_INVOKABLE bool land(const QStringList &urls, int possibleActions, int proposedAction, int modifiers, const QPointF &globalPos, QObject *window);

    /// The clipboard holds something KIO can paste into the folder (files,
    /// text or an image). Read from the system clipboard, which plasmashell
    /// can see without keyboard focus.
    Q_INVOKABLE bool canPaste() const;

    /// Pastes the clipboard into the folder as Plasma's folder view does
    /// (files are copied, or moved when they were cut; other data becomes a
    /// new file, KIO asks its name). False when there is nothing to paste.
    Q_INVOKABLE bool paste(QObject *window);

    /// A new, empty folder or file in the folder, named "New Folder" or
    /// "New File.txt" (or with a number when the name is taken).
    Q_INVOKABLE bool createFolder();
    Q_INVOKABLE bool createFile();

    /// The card's own URL for an item (desktop:/<name>) as a local file URL
    /// in the folder; other URLs unchanged.
    Q_INVOKABLE QString localUrl(const QString &url) const;

    /// Context pies' file pie (or folder pie) for `urls`, around the icon at
    /// `globalRect` (tick-tock-context-pies, org.ticktock.ContextPies
    /// ShowFileActionsAround: a hollow ring around an icon of at most 200 px
    /// each way, rule 2.32). A context pies without that call gets
    /// ShowFileActions at the rect's middle. False at once when its service
    /// is not on the session bus; otherwise true, and filePieShown reports
    /// the answer.
    Q_INVOKABLE bool showFileActions(const QStringList &urls, const QRectF &globalRect);

private:
    void showFileActionsAt(const QStringList &urls, const QPoint &globalPos);
    QUrl freeName(const QString &name);
    QSet<QString> m_creating; ///< Names of News still being created.

Q_SIGNALS:
    /// A file or folder landed in the card's folder.
    void landed(const QUrl &url);
    /// The drop is over: done, cancelled or failed.
    void finished(bool ok, const QString &error);
    /// The answer of showFileActions: whether context pies opened a pie.
    void filePieShown(bool opened, const QString &error);
};
