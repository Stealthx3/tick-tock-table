// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later

#include "ticktock_table.h"
#include "ticktock_table_version.h"

namespace ticktock::table
{
std::string_view version() noexcept
{
    return TICKTOCK_TABLE_VERSION_STRING;
}
}
