// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later

#include "contextstroke.h"

#include "tablelog.h"

#include <QDBusConnection>
#include <QDBusMessage>

using namespace Qt::StringLiterals;

void ContextStroke::begin(const QPointF &global)
{
    static int strokes = 0; // every Table's, so no two share a name
    m_path = u"table/%1"_s.arg(++strokes);
    m_at = global.toPoint();
    send(u"ExpectStroke"_s, {m_path, m_at.x(), m_at.y()});
}

void ContextStroke::move(const QPointF &global)
{
    const QPoint at = global.toPoint();
    if (m_path.isEmpty() || at == m_at) {
        return;
    }
    m_at = at;
    send(u"Stroke"_s, {m_path, at.x(), at.y(), true, false});
}

void ContextStroke::release(const QPointF &global, bool moved)
{
    if (m_path.isEmpty()) {
        return;
    }
    const QPoint at = global.toPoint();
    qCInfo(lcTable).nospace().noquote() << "tick-tock-table: context pie stroke let go at " << at.x() << "," << at.y() << (moved ? " after a slide" : " in place");
    send(u"Stroke"_s, {m_path, at.x(), at.y(), moved, true});
    m_path.clear();
}

void ContextStroke::cancel(bool close)
{
    if (m_path.isEmpty()) {
        return;
    }
    qCInfo(lcTable) << "tick-tock-table: context pie stroke cancelled" << (close ? "(no hold after all)" : "");
    send(u"CancelStroke"_s, {m_path, close});
    m_path.clear();
}

void ContextStroke::send(const QString &method, const QVariantList &arguments) const
{
    QDBusMessage call = QDBusMessage::createMethodCall(u"org.ticktock.ContextPies"_s, u"/ContextPies"_s, u"org.ticktock.ContextPies"_s, method);
    call.setArguments(arguments);
    call.setAutoStartService(false); // never the reason it starts
    QDBusConnection::sessionBus().send(call); // wants no answer
}

#include "moc_contextstroke.cpp"
