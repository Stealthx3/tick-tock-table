// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// Whether any Tick-Tock pie is open in the session: its process owns
// org.ticktock.ActivePie (tick-tock-pie-engine docs/one-pie.md). A press that
// reaches the Table while another pie is open is the press that dismisses
// that pie, as a click outside a menu closes the menu: it opens no Table pie
// (live walk LW-13: a right-click on a Timepiece slice fell through and
// opened a widget pie). dismissOthers() closes the other pie the way the
// engine does, by taking the name over and giving it back.
// One object for the whole plasmashell process.

#pragma once

#include <QDBusServiceWatcher>
#include <QObject>
#include <qqmlregistration.h>

class QQmlEngine;
class QJSEngine;

class TableActivePie : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    /// A pie is open somewhere in the session (this process's included).
    Q_PROPERTY(bool open READ isOpen NOTIFY openChanged)

public:
    static TableActivePie *instance();
    static TableActivePie *create(QQmlEngine *, QJSEngine *);

    bool isOpen() const;

    /// Closes the open pie of another process: its engine dismisses it when
    /// it loses the name. Nothing is chosen in it.
    Q_INVOKABLE void dismissOthers();

Q_SIGNALS:
    void openChanged();

private:
    explicit TableActivePie(QObject *parent = nullptr);
    void setOpen(bool open);

    QDBusServiceWatcher m_watcher;
    bool m_open = false;
};
