// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// Where The Timepiece is, as it publishes it on D-Bus (org.ticktock.Timepiece:
// Footprint and Screen), asked once a second since it signals no change, and
// where a widget on it goes (widgetclear.h).

#pragma once

#include <QObject>
#include <QRectF>
#include <QTimer>
#include <QVariant>
#include <qqmlregistration.h>

class TimepieceArea : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

public:
    explicit TimepieceArea(QObject *parent = nullptr);

    /// The point `widget` moves to so that it leaves `keepOut`, or undefined:
    /// it is clear already, or there is no free spot.
    Q_INVOKABLE QVariant clearSpot(const QRectF &widget, const QRectF &keepOut, const QVariantList &others, const QRectF &screen) const;

Q_SIGNALS:
    /// The latest answer, in the coordinates of the screen named. Sent every
    /// time, so a widget dropped onto The Timepiece is seen too.
    void reported(const QRectF &footprint, const QString &screen);

private:
    void ask();
    QTimer m_timer;
};
