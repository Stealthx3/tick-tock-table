// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later

#include "dialtime.h"

#include <clockdial.h>

#include <QColor>

namespace
{
QColor color(ticktock::table::Rgb c)
{
    return QColor::fromRgbF(float(c.r), float(c.g), float(c.b));
}
}

double ClockDial::handAngle(const QDateTime &time) const
{
    const QTime t = time.toLocalTime().time();
    return ticktock::table::hourHandAngle(t.hour(), t.minute());
}

QVariantMap ClockDial::tint(const QDateTime &time) const
{
    using namespace Qt::StringLiterals;
    const QTime t = time.toLocalTime().time();
    const ticktock::table::DialTint d = ticktock::table::dialTint(t.hour(), t.minute());
    return {
        {u"top"_s, color(d.top)},
        {u"middle"_s, color(d.middle)},
        {u"bottom"_s, color(d.bottom)},
        {u"glow"_s, color(d.glow)},
        {u"glowOpacity"_s, d.glowOpacity},
        {u"dial"_s, color(d.dial)},
        {u"hand"_s, color(d.hand)},
        {u"ringOpacity"_s, d.ringOpacity},
        {u"tickOpacity"_s, d.tickOpacity},
        {u"markOpacity"_s, d.markOpacity},
        {u"handOpacity"_s, d.handOpacity},
    };
}

#include "moc_dialtime.cpp"
