// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The Table's own layer-shell surfaces (the pie's and the widget overlay's)
// on the output of their Table, at that output's scale.
//
// On Wayland, setting a window's screen is not enough: a new surface goes to
// the output under the window's geometry, which stays at 0,0 (the first
// output) unless it is moved. So the Table on a second output drew its pie on
// the first, at the second's local point: the wrong screen, far from the
// pointer (the maintainer's workstation, 2026-12-13). And a surface shown
// again on another output keeps the scale it had there, since KWin sends no
// new fractional scale for it (tick-tock-home-search#103).

#pragma once

#include <QHash>
#include <QObject>
#include <QPointer>
#include <QRect>
#include <qqmlregistration.h>

class QQmlEngine;
class QJSEngine;
class QWindow;

class TableSurfaces : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

public:
    static TableSurfaces *create(QQmlEngine *, QJSEngine *);

    /// Logs, under `label`, the output and device pixel ratio of `window`'s
    /// surface each time it is shown and each time its scale changes.
    Q_INVOKABLE void watch(QWindow *window, const QString &label);

    /// Before `window` (hidden) is shown: puts it on the output named
    /// `screenName`, with that output's geometry. When its surface was made
    /// for another output, geometry or scale, the surface is dropped, so the
    /// next show makes a new one there.
    Q_INVOKABLE void place(QWindow *window, const QString &screenName);

    /// Test and debugging aid: "<output> <device pixel ratio>" of `window`.
    Q_INVOKABLE QString surface(QWindow *window) const;

protected:
    bool eventFilter(QObject *watched, QEvent *event) override;

private:
    explicit TableSurfaces(QObject *parent = nullptr);
    struct Placed {
        QString screen;
        QRect geometry;
        qreal scale = 0;
    };
    QHash<QWindow *, Placed> m_placed;
    QHash<QWindow *, QString> m_watched;
};
