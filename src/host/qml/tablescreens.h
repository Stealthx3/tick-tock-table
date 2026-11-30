// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// Other screen in the widget pie (rule 2.39, atlas p. 74: "Moves it to another
// screen"): finds the other screens' Tables and moves a widget to one with
// libplasma's Containment::addApplet, which carries the widget and its
// settings over. Each screen keeps its own widgets (rule 5.9).

#pragma once

#include <QObject>
#include <QStringList>
#include <qqmlregistration.h>

class TableScreens : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

public:
    using QObject::QObject;

    /// The screens, other than the widget's own, that have a desktop
    /// containment in the same activity, by screen name, in screen order.
    /// `applet` is the widget's Plasma::Applet (`Plasmoid` of the widget).
    Q_INVOKABLE QStringList otherScreens(QObject *applet) const;

    /// Moves the widget to the Table on `screenName`. False when there is none.
    Q_INVOKABLE bool moveToScreen(QObject *applet, const QString &screenName) const;
};
