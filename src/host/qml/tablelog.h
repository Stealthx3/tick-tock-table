// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The Table's test and debugging output ("tick-tock-table: ..."): off below
// warnings unless QT_LOGGING_RULES turns org.ticktock.table.info on, as the
// e2e tests do. The QML uses the same category name (audit P-08).

#pragma once

#include <QLoggingCategory>

Q_DECLARE_LOGGING_CATEGORY(lcTable)
