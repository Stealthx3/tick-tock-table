// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The Table card (artbook rule 5.6): files live in a card, not on the
// wallpaper. The card is Plasma's folder view widget on ~/Desktop; this type
// lands files dropped on bare wallpaper there, through KIO's own drop job,
// the one the folder view uses (Move, Copy or Link as KIO decides or asks).

#pragma once

#include <QObject>
#include <QPointF>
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

Q_SIGNALS:
    /// A file or folder landed in the card's folder.
    void landed(const QUrl &url);
    /// The drop is over: done, cancelled or failed.
    void finished(bool ok, const QString &error);
};
