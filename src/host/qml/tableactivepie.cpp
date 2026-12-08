// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later

#include "tableactivepie.h"

#include "tablelog.h"

#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDebug>
#include <QJSEngine>
#include <QQmlEngine>

using namespace Qt::StringLiterals;

static const QString ActivePie = u"org.ticktock.ActivePie"_s;

TableActivePie *TableActivePie::instance()
{
    static TableActivePie *pie = new TableActivePie;
    return pie;
}

TableActivePie *TableActivePie::create(QQmlEngine *, QJSEngine *)
{
    TableActivePie *p = instance();
    QJSEngine::setObjectOwnership(p, QJSEngine::CppOwnership); // shared by every screen's engine
    return p;
}

TableActivePie::TableActivePie(QObject *parent)
    : QObject(parent)
    , m_watcher(ActivePie, QDBusConnection::sessionBus(), QDBusServiceWatcher::WatchForOwnerChange)
{
    // Another process's pie only: this process's own pies (the Table's and
    // the widgets') are the engine's business, and its name may still be
    // held for a moment after one closes.
    const QString me = QDBusConnection::sessionBus().baseService();
    connect(&m_watcher, &QDBusServiceWatcher::serviceOwnerChanged, this, [this, me](const QString &, const QString &, const QString &owner) {
        setOpen(!owner.isEmpty() && owner != me);
    });
    // Asked once without waiting, then followed.
    QDBusMessage call = QDBusMessage::createMethodCall(u"org.freedesktop.DBus"_s, u"/org/freedesktop/DBus"_s, u"org.freedesktop.DBus"_s, u"GetNameOwner"_s);
    call << ActivePie;
    auto *watcher = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(call, 2000), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, me](QDBusPendingCallWatcher *w) {
        const QDBusPendingReply<QString> reply = *w;
        w->deleteLater();
        setOpen(reply.isValid() && !reply.value().isEmpty() && reply.value() != me);
    });
}

bool TableActivePie::isOpen() const
{
    return m_open;
}

void TableActivePie::setOpen(bool open)
{
    if (open == m_open) {
        return;
    }
    m_open = open;
    Q_EMIT openChanged();
}

void TableActivePie::dismissOthers()
{
    QDBusConnectionInterface *bus = QDBusConnection::sessionBus().interface();
    if (!bus) {
        return;
    }
    // As the engine's ActivePie does on a summon: replace the owner (which
    // allows it), so its pie closes as Dismissed, then give the name back.
    // Both calls are asynchronous; the bus daemon keeps their order.
    QDBusMessage request = QDBusMessage::createMethodCall(u"org.freedesktop.DBus"_s, u"/org/freedesktop/DBus"_s, u"org.freedesktop.DBus"_s, u"RequestName"_s);
    request << ActivePie << uint(0x1 | 0x2 | 0x4); // allow replacement, replace existing, do not queue
    QDBusConnection::sessionBus().asyncCall(request);
    QDBusMessage release = QDBusMessage::createMethodCall(u"org.freedesktop.DBus"_s, u"/org/freedesktop/DBus"_s, u"org.freedesktop.DBus"_s, u"ReleaseName"_s);
    release << ActivePie;
    QDBusConnection::sessionBus().asyncCall(release);
    qCInfo(lcTable) << "tick-tock-table: a press on the Table closed another pie; no Table pie opens";
}

#include "moc_tableactivepie.cpp"
