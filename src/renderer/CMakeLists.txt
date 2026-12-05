# SPDX-FileCopyrightText: Tick-Tock contributors
# SPDX-License-Identifier: GPL-2.0-or-later

# Renderer layer: QML module org.ticktock.table. Depends on Qt and the core, never on Plasma.
ecm_add_qml_module(TickTockTableQml URI "org.ticktock.table" VERSION 0.1 GENERATE_PLUGIN_SOURCE)
target_sources(TickTockTableQml PRIVATE moduleinfo.cpp moduleinfo.h tablepiemenu.cpp tablepiemenu.h dialtime.cpp dialtime.h
    ambiancelevel.cpp ambiancelevel.h)
target_link_libraries(TickTockTableQml PRIVATE Qt6::Qml Qt6::Quick Qt6::Gui TickTock::TableCore)
# With the pie engine in the same build or installed, the pies carry the
# person's orders for the fan forms (formlayouts.h).
if(NOT TARGET TickTock::PieEngineCore)
    find_package(TickTockPieEngine 0.1 QUIET)
endif()
if(TARGET TickTock::PieEngineCore)
    target_link_libraries(TickTockTableQml PRIVATE TickTock::PieEngineCore)
    target_compile_definitions(TickTockTableQml PRIVATE TICKTOCK_WITH_PIEENGINE)
endif()
ecm_finalize_qml_module(TickTockTableQml DESTINATION ${KDE_INSTALL_QMLDIR})
