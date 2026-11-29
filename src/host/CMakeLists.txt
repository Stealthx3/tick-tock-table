# SPDX-FileCopyrightText: Tick-Tock contributors
# SPDX-License-Identifier: GPL-2.0-or-later

# Host layer: Plasma-facing code, versioned with Plasma (KDE foundations p. 10).
# Milestone M0 placeholder that only proves the Plasma dependency resolves.
add_library(tick_tock_table_host STATIC hostinfo.cpp)
add_library(TickTock::TableHost ALIAS tick_tock_table_host)
set_target_properties(tick_tock_table_host PROPERTIES EXPORT_NAME TableHost POSITION_INDEPENDENT_CODE ON)
target_include_directories(tick_tock_table_host PUBLIC
    "$<BUILD_INTERFACE:${CMAKE_CURRENT_SOURCE_DIR}>"
    "$<INSTALL_INTERFACE:${KDE_INSTALL_INCLUDEDIR}/TickTock/Table>"
)
target_link_libraries(tick_tock_table_host PUBLIC TickTock::TableCore PRIVATE Plasma::Plasma)
install(TARGETS tick_tock_table_host EXPORT TickTockTableTargets ${KDE_INSTALL_TARGETS_DEFAULT_ARGS})
install(FILES ticktock_table_host.h DESTINATION "${KDE_INSTALL_INCLUDEDIR}/TickTock/Table")
