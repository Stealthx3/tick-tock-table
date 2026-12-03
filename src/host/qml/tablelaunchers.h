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

#pragma once

#include <QList>
#include <QObject>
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

    /// A Table (its root item, with `outputName` and
    /// addLauncher(path, id) → bool).
    Q_INVOKABLE void add(QObject *table);
    Q_INVOKABLE void remove(QObject *table);

    /// The desktop file of the app with this id (".desktop" optional), or
    /// "" when no such app is installed.
    Q_INVOKABLE QString desktopFile(const QString &app) const;

public Q_SLOTS:
    Q_SCRIPTABLE bool AddLauncher(const QString &app);

private:
    explicit TableLaunchers(QObject *parent = nullptr);
    QList<QPointer<QObject>> m_tables;
};
