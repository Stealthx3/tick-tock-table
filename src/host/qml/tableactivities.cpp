// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later

#include "tableactivities.h"

#include "tablelog.h"

#include <ambiance.h>

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDebug>
#include <QJSEngine>
#include <QQmlEngine>

using namespace Qt::StringLiterals;

static const QString Service = u"org.kde.ActivityManager"_s;
static const QString Path = u"/ActivityManager/Activities"_s;
static const QString Iface = u"org.kde.ActivityManager.Activities"_s;

TableActivities *TableActivities::instance()
{
    static TableActivities *activities = new TableActivities;
    return activities;
}

TableActivities *TableActivities::create(QQmlEngine *, QJSEngine *)
{
    TableActivities *a = instance();
    QJSEngine::setObjectOwnership(a, QJSEngine::CppOwnership); // shared by every screen's engine
    return a;
}

TableActivities::TableActivities(QObject *parent)
    : QObject(parent)
{
    QDBusConnection bus = QDBusConnection::sessionBus();
    bus.connect(Service, Path, Iface, u"CurrentActivityChanged"_s, this, SLOT(setCurrentActivity(QString)));
    // Asked without waiting: kactivitymanagerd may be starting with the
    // session, and plasmashell must not block on it.
    const QDBusMessage call = QDBusMessage::createMethodCall(Service, Path, Iface, u"CurrentActivity"_s);
    auto *watcher = new QDBusPendingCallWatcher(bus.asyncCall(call, 5000), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this](QDBusPendingCallWatcher *w) {
        const QDBusPendingReply<QString> reply = *w;
        w->deleteLater();
        if (reply.isValid()) {
            setCurrentActivity(reply.value());
        } else {
            qCInfo(lcTable) << "tick-tock-table: no activity manager; every Table counts as the current activity's:" << reply.error().message();
        }
    });
}

QString TableActivities::currentActivity() const
{
    return m_current;
}

QObject *TableActivities::ambianceOwner() const
{
    return m_owner;
}

void TableActivities::setCurrentActivity(const QString &id)
{
    if (id == m_current) {
        return;
    }
    m_current = id;
    Q_EMIT currentActivityChanged();
}

void TableActivities::enroll(QObject *table, int containmentId, int screen, bool current)
{
    if (!table) {
        return;
    }
    bool found = false;
    for (Entry &e : m_tables) {
        if (e.table == table) {
            e.containmentId = containmentId;
            e.screen = screen;
            e.current = current;
            found = true;
        }
    }
    if (!found) {
        m_tables.append({table, containmentId, screen, current});
    }
    elect();
}

void TableActivities::withdraw(QObject *table)
{
    m_tables.removeIf([table](const Entry &e) {
        return !e.table || e.table == table;
    });
    elect();
}

void TableActivities::elect()
{
    std::vector<ticktock::table::AmbianceCandidate> candidates;
    for (const Entry &e : std::as_const(m_tables)) {
        if (e.table) {
            candidates.push_back({e.containmentId, e.screen, e.current});
        }
    }
    const int id = ticktock::table::ambianceOwner(candidates);
    QObject *owner = nullptr;
    for (const Entry &e : std::as_const(m_tables)) {
        if (e.table && e.containmentId == id) {
            owner = e.table;
        }
    }
    if (owner == m_owner) {
        return;
    }
    m_owner = owner;
    qCInfo(lcTable).noquote() << "tick-tock-table: ambiance owner is" << (owner ? u"containment %1"_s.arg(id) : u"none"_s);
    Q_EMIT ambianceOwnerChanged();
}

#include "moc_tableactivities.cpp"
