// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// Whether a Plasma package (a widget, a wallpaper) is installed, so a slice
// that needs one can stay dimmed without it (rules 2.28, 2.30).

#pragma once

#include <QObject>
#include <QString>
#include <qqmlregistration.h>

class TablePackages : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

public:
    using QObject::QObject;

    /// `structure` is the package type, such as "Plasma/Wallpaper"; `id` the
    /// plugin id, such as "org.ticktock.table.dial".
    Q_INVOKABLE bool installed(const QString &structure, const QString &id) const;
};
