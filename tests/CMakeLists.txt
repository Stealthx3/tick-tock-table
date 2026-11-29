# SPDX-FileCopyrightText: Tick-Tock contributors
# SPDX-License-Identifier: GPL-2.0-or-later

# Milestone M0 placeholder test: the core reports the project version.
add_executable(table_core_version_test core_version_test.cpp)
target_link_libraries(table_core_version_test PRIVATE TickTock::TableCore)
target_compile_definitions(table_core_version_test PRIVATE EXPECTED_VERSION="${PROJECT_VERSION}")
add_test(NAME tick-tock-table.core.version COMMAND table_core_version_test)
