// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The clock-dial wallpaper's hand and tint for QML (artbook rule 5.4). The
// numbers come from the core (clockdial.h); this is glue only.

#pragma once

#include <QDateTime>
#include <QObject>
#include <QVariantMap>
#include <qqmlregistration.h>

class ClockDial : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

public:
    using QObject::QObject;

    /// The hour hand at `time` (local), degrees clockwise from 12 o'clock.
    Q_INVOKABLE double handAngle(const QDateTime &time) const;

    /// The colours at `time` (local): top, bottom, dial and hand (colors),
    /// dialOpacity and handOpacity (numbers).
    Q_INVOKABLE QVariantMap tint(const QDateTime &time) const;
};
