// SPDX-FileCopyrightText: Tick-Tock contributors
// SPDX-License-Identifier: GPL-2.0-or-later

#include <ticktock_table.h>

#include <cstdio>

int main()
{
    const auto v = ticktock::table::version();
    std::printf("found tick-tock-table %.*s\n", int(v.size()), v.data());
    return v.empty() ? 1 : 0;
}
