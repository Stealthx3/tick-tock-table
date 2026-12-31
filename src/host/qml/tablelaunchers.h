// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// App launchers on the Table (exit check 5.5): the app-icon pie's Pin ▸ Add
// to Table (tick-tock-context-pies) puts an app's launcher on the Table on
// plasmashell's D-Bus connection:
//   org.kde.plasmashell /org/ticktock/Table org.ticktock.Table
//   AddLauncher(s app) → b
// `app` is a desktop file id (".desktop" optional). The launcher is Plasma's
// own launcher widget (org.kde.plasma.icon), added to the Table on the
// screen in use (KWin's active output). False when no such app is
// installed, when that Table already has a launcher for it, or when no
// Table could add it.
//
// A right-click on a Table launcher opens context pies' app-icon pie
// (maintainer decision, 2026-12-03). Its More slice for the launcher's
// widget pie calls ShowWidgetPie(s app) → b here: false when no Table
// launcher of that app was right-clicked.
//
// RemoveLauncher(s app) → b takes the launcher that was right-clicked last
// off its Table, as the widget pie's Remove does (Plasma's "Widget Removed"
// notification can undo it). The app stays installed. Only that launcher
// goes, not one of the same app on another screen. False when the launcher
// right-clicked last is not one of that app, when it was removed already, or
// when widgets are locked. CanRemoveLauncher(s app) → b says whether it would
// remove one, so a pie can dim its slice.
//
// The home pie's Context slice over the Table, where context pies found no
// window, calls ShowTablePieAt(i x, i y) → b: the pie a right-click at that
// global logical point gives (the Table pie on bare wallpaper, a widget's pie
// on a widget), on the Table of the output under it, as clicked. False when
// no Table of the current activity is there, a window covers it, or the
// widget overlay is up.

#pragma once

#include <QList>
#include <QObject>
#include <QPoint>
#include <QPointF>
#include <QPointer>
#include <qqmlregistration.h>

class QQmlEngine;
class QJSEngine;

class TableLaunchers : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    Q_CLASSINFO("D-Bus Interface", "org.ticktock.Table")

public:
    static TableLaunchers *instance();
    static TableLaunchers *create(QQmlEngine *, QJSEngine *);

    /// A Table (its root item, with `outputName`, addLauncher(path, id) →
    /// bool, showLauncherWidgetPie(id) → bool, canRemoveLauncher(id) →
    /// bool, removeLauncher(id) → bool and showTablePieAt(x, y) → bool).
    Q_INVOKABLE void add(QObject *table);
    Q_INVOKABLE void remove(QObject *table);

    /// True when another registered Table's QML function `method` (taking no
    /// argument) returns true: the shared Table card asks whether another
    /// screen already has it.
    Q_INVOKABLE bool anyOther(QObject *self, const QString &method) const;

    /// The desktop file of the app with this id (".desktop" optional), or
    /// "" when no such app is installed.
    Q_INVOKABLE QString desktopFile(const QString &app) const;

    /// Context pies' app-icon pie for `table`'s launcher of `app` at `globalPos`
    /// (ShowLauncherActions; ShowAppActions with a context pies without it).
    /// False at once when context pies is not on the bus; otherwise true,
    /// and appPieShown reports the answer.
    Q_INVOKABLE bool showAppPie(QObject *table, const QString &app, const QPointF &globalPos);

public Q_SLOTS:
    Q_SCRIPTABLE bool AddLauncher(const QString &app);
    Q_SCRIPTABLE bool CanRemoveLauncher(const QString &app);
    Q_SCRIPTABLE bool RemoveLauncher(const QString &app);
    Q_SCRIPTABLE bool ShowWidgetPie(const QString &app);
    Q_SCRIPTABLE bool ShowTablePieAt(int x, int y);

Q_SIGNALS:
    /// The answer of showAppPie: whether context pies opened a pie, and by
    /// which call (or the error).
    void appPieShown(bool opened, const QString &how);

private:
    explicit TableLaunchers(QObject *parent = nullptr);
    void callAppPie(const QString &method, const QString &app, const QPoint &at);
    /// The answer of `method`(app) of the Table whose launcher was
    /// right-clicked last; false without one. Only that Table: two screens
    /// can each have a launcher of the same app.
    bool askClicked(const char *method, const QString &app);
    QList<QPointer<QObject>> m_tables;
    QPointer<QObject> m_clicked; ///< The Table whose launcher was right-clicked last.
};
