// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The Table's words in the user's language (audit P-07). The core stays C++
// standard library only, so its menu documents carry English labels; the
// host translates the ones it knows (every fixed slice label and
// description) in the catalogue "tick-tock-table" before a pie opens.
// Names (widgets, desktops, screens) pass through as they are.

#pragma once

#include <QObject>
#include <QString>
#include <qqmlregistration.h>

namespace ticktock::table::host
{
/// The menu document (org.ticktock.menu) with every known label and
/// description translated; anything else, and a document that does not
/// parse, unchanged.
QString translateMenuDocument(const QString &json);
}

class TableI18n : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

public:
    using QObject::QObject;

    Q_INVOKABLE QString menu(const QString &json) const;
};
