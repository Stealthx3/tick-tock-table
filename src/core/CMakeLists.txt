# SPDX-FileCopyrightText: Tick-Tock contributors
# SPDX-License-Identifier: GPL-2.0-or-later

add_library(tick_tock_table_core STATIC version.cpp tablepie.cpp tablepie.h screens.cpp screens.h clockdial.cpp clockdial.h ambiance.cpp ambiance.h animationspeed.h widgetclear.cpp widgetclear.h)
add_library(TickTock::TableCore ALIAS tick_tock_table_core)
set_target_properties(tick_tock_table_core PROPERTIES
    EXPORT_NAME TableCore
    POSITION_INDEPENDENT_CODE ON
)
target_include_directories(tick_tock_table_core PUBLIC
    "$<BUILD_INTERFACE:${CMAKE_CURRENT_SOURCE_DIR}>"
    "$<BUILD_INTERFACE:${CMAKE_CURRENT_BINARY_DIR}>"
    "$<INSTALL_INTERFACE:${KDE_INSTALL_INCLUDEDIR}/TickTock/Table>"
)
target_compile_features(tick_tock_table_core PUBLIC cxx_std_20)

install(TARGETS tick_tock_table_core EXPORT TickTockTableTargets ${KDE_INSTALL_TARGETS_DEFAULT_ARGS})
install(FILES
    ticktock_table.h
    tablepie.h
    screens.h
    clockdial.h
    ambiance.h
    animationspeed.h
    "${CMAKE_CURRENT_BINARY_DIR}/ticktock_table_version.h"
    DESTINATION "${KDE_INSTALL_INCLUDEDIR}/TickTock/Table"
)
