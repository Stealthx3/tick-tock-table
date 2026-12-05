// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later

#include "timepiecearea.h"

#include "widgetclear.h"

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCall>
#include <QDBusPendingReply>
#include <QPointF>

using namespace Qt::StringLiterals;

TimepieceArea::TimepieceArea(QObject *parent)
    : QObject(parent)
{
    connect(&m_timer, &QTimer::timeout, this, &TimepieceArea::ask);
    m_timer.start(1000);
}

void TimepieceArea::ask()
{
    auto call = QDBusMessage::createMethodCall(u"org.ticktock.Timepiece"_s, u"/Timepiece"_s, u"org.freedesktop.DBus.Properties"_s, u"GetAll"_s);
    call << u"org.ticktock.Timepiece"_s;
    call.setAutoStartService(false);
    auto *watcher = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(call, 900), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this](QDBusPendingCallWatcher *w) {
        const QDBusPendingReply<QVariantMap> reply = *w;
        w->deleteLater();
        if (reply.isError()) {
            return;
        }
        // "x,y,width,height"
        const QStringList n = reply.value().value(u"Footprint"_s).toString().split(u',');
        if (n.size() == 4) {
            Q_EMIT reported(QRectF(n[0].toDouble(), n[1].toDouble(), n[2].toDouble(), n[3].toDouble()),
                            reply.value().value(u"Screen"_s).toString());
        }
    });
}

QVariant TimepieceArea::clearSpot(const QRectF &widget, const QRectF &keepOut, const QVariantList &others, const QRectF &screen) const
{
    const auto area = [](const QRectF &r) {
        return ticktock::table::Area{r.x(), r.y(), r.width(), r.height()};
    };
    std::vector<ticktock::table::Area> rest;
    for (const QVariant &o : others) {
        rest.push_back(area(o.toRectF()));
    }
    const auto spot = ticktock::table::clearSpot(area(widget), area(keepOut), rest, area(screen));
    return spot ? QVariant(QPointF(spot->x, spot->y)) : QVariant();
}

#include "moc_timepiecearea.cpp"
