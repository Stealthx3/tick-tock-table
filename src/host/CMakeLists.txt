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

# The QML module org.ticktock.table.host: what the Table's QML cannot do from
# QML alone. Screens (Mirror, Extend, Only this) on libkscreen, which is
# optional: without it those slices stay dimmed. Other screen on libplasma.
# The Table card's drops on KIO.
find_package(Qt6 ${QT_MIN_VERSION} REQUIRED COMPONENTS Qml Quick Gui DBus)
find_package(KF6Screen 6 QUIET)
find_package(KF6 ${KF_MIN_VERSION} REQUIRED COMPONENTS KIO GuiAddons Package WindowSystem Config Service I18n GlobalAccel)
# The Table's package draws its pies in the active theme (org.ticktock.themes).
ecm_add_qml_module(TickTockTableHostQml URI "org.ticktock.table.host" VERSION 0.1 GENERATE_PLUGIN_SOURCE
    DEPENDENCIES "QtQuick" "org.ticktock.themes")
target_include_directories(TickTockTableHostQml PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/qml")
target_sources(TickTockTableHostQml PRIVATE qml/screenlayout.cpp qml/screenlayout.h qml/tablescreens.cpp qml/tablescreens.h
    qml/tablecard.cpp qml/tablecard.h qml/tablepackages.cpp qml/tablepackages.h
    qml/overlayrouter.cpp qml/overlayrouter.h qml/overlayshield.cpp qml/overlayshield.h qml/tableeffects.cpp qml/tableeffects.h
    qml/tablesettings.cpp qml/tablesettings.h qml/plasmaspeed.cpp qml/plasmaspeed.h qml/summonkeyconfig.cpp qml/summonkeyconfig.h qml/tablelaunchers.cpp qml/tablelaunchers.h
    qml/tablei18n.cpp qml/tablei18n.h
    qml/tableactivepie.cpp qml/tableactivepie.h
    qml/tableactivities.cpp qml/tableactivities.h
    qml/widgetholddrag.cpp qml/widgetholddrag.h
    qml/contextstroke.cpp qml/contextstroke.h
    qml/tablesurfaces.cpp qml/tablesurfaces.h
    qml/tablelog.cpp qml/tablelog.h)
# The Table's user settings: the [Table] group of ticktockrc (decision 18),
# a KConfigXT class generated from table.kcfg. The .kcfg is installed so a
# settings app can read its entries.
kconfig_add_kcfg_files(TickTockTableHostQml settings/tableconfig.kcfgc)
install(FILES settings/table.kcfg DESTINATION ${KDE_INSTALL_KCFGDIR})
target_link_libraries(TickTockTableHostQml PRIVATE Qt6::Qml Qt6::Quick Qt6::Gui Plasma::Plasma KF6::KIOWidgets KF6::GuiAddons KF6::Package KF6::WindowSystem KF6::ConfigCore KF6::ConfigGui KF6::Service KF6::I18n KF6::GlobalAccel Qt6::DBus TickTock::TableCore)
# One catalogue for the Table's words, C++ and QML alike (Messages.sh).
target_compile_definitions(TickTockTableHostQml PRIVATE TRANSLATION_DOMAIN="tick-tock-table")
if(KF6Screen_FOUND)
    target_link_libraries(TickTockTableHostQml PRIVATE KF6::Screen)
    target_compile_definitions(TickTockTableHostQml PRIVATE TICKTOCK_WITH_KSCREEN)
    message(STATUS "tick-tock-table: Screens through libkscreen ${KF6Screen_VERSION}")
else()
    message(STATUS "tick-tock-table: libkscreen (KF6Screen) not found: Mirror, Extend and Only this stay dimmed")
endif()
set(TICKTOCK_TABLE_WITH_KSCREEN ${KF6Screen_FOUND} CACHE INTERNAL "")
# LayerShellQt 6.6 and later take a layer surface's output directly
# (TableSurfaces); before, it follows the window's screen and geometry.
find_package(LayerShellQt QUIET)
if(LayerShellQt_FOUND AND LayerShellQt_VERSION VERSION_GREATER_EQUAL 6.6)
    target_link_libraries(TickTockTableHostQml PRIVATE LayerShellQt::Interface)
    target_compile_definitions(TickTockTableHostQml PRIVATE TICKTOCK_TABLE_LAYERSHELL_SCREEN)
endif()
ecm_finalize_qml_module(TickTockTableHostQml DESTINATION ${KDE_INSTALL_QMLDIR})

# The Table pie on Plasma's own desktop (the maintainer, 2026-12-17): a
# containment action, org.ticktock.tablepie, that the shell package's
# defaults set as the desktops' right-button action. On a desktop whose
# layout is Plasma's Desktop or Folder View it puts the Table's
# PlasmaDesktopPie.qml over Plasma's containment; on the Table it does
# nothing. Built into <build>/bin/plasma/containmentactions as well, for the
# tests (QT_PLUGIN_PATH).
find_package(Qt6 ${QT_MIN_VERSION} REQUIRED COMPONENTS Widgets)
find_package(PlasmaQuick 6 REQUIRED)
find_package(KF6 ${KF_MIN_VERSION} REQUIRED COMPONENTS CoreAddons)
kcoreaddons_add_plugin(ticktock_tablepie_action
    SOURCES containmentactions/tablepieaction.cpp containmentactions/tablepieaction.h
    INSTALL_NAMESPACE "plasma/containmentactions")
set_target_properties(ticktock_tablepie_action PROPERTIES OUTPUT_NAME org.ticktock.tablepie)
target_link_libraries(ticktock_tablepie_action PRIVATE Qt6::Widgets Qt6::Qml Qt6::Quick Plasma::Plasma Plasma::PlasmaQuick KF6::ConfigCore KF6::CoreAddons)

# The static pies' descriptors, which System Settings edits them from
# (tick-tock-themes docs/pie-layouts.md).
install(FILES pies/table.json pies/widget.json DESTINATION ${KDE_INSTALL_DATADIR}/tick-tock/pies)

# The Table and the widget overlay: two Plasma containment packages, pure QML.
# They import org.ticktock.table (this project's renderer), org.ticktock.pieengine
# and org.ticktock.input at run time.
find_package(KF6 ${KF_MIN_VERSION} REQUIRED COMPONENTS Package)
set(TICKTOCK_TABLE_PACKAGES org.ticktock.table org.ticktock.table.overlay)
foreach(_pkg IN LISTS TICKTOCK_TABLE_PACKAGES)
    kpackage_install_package(packages/${_pkg} ${_pkg} plasmoids plasma)
endforeach()
# The clock-dial wallpaper (rule 5.4), a wallpaper package.
kpackage_install_package(packages/org.ticktock.table.dial org.ticktock.table.dial wallpapers plasma)

# A copy in the build tree (<build>/share/plasma/plasmoids), so the nested
# session and the tests find the packages without installing them:
# XDG_DATA_DIRS=<build>/share:... In tick-tock-shell's integration build this
# is the same folder its shell package is staged in.
set(TICKTOCK_TABLE_STAGE_DIR "${CMAKE_BINARY_DIR}/share" CACHE INTERNAL "")
set(_stage_commands "")
foreach(_pkg IN LISTS TICKTOCK_TABLE_PACKAGES)
    list(APPEND _stage_commands
        COMMAND ${CMAKE_COMMAND} -E rm -rf "${TICKTOCK_TABLE_STAGE_DIR}/plasma/plasmoids/${_pkg}"
        COMMAND ${CMAKE_COMMAND} -E copy_directory "${CMAKE_CURRENT_SOURCE_DIR}/packages/${_pkg}"
            "${TICKTOCK_TABLE_STAGE_DIR}/plasma/plasmoids/${_pkg}")
endforeach()
list(APPEND _stage_commands
    COMMAND ${CMAKE_COMMAND} -E rm -rf "${TICKTOCK_TABLE_STAGE_DIR}/plasma/wallpapers/org.ticktock.table.dial"
    COMMAND ${CMAKE_COMMAND} -E copy_directory "${CMAKE_CURRENT_SOURCE_DIR}/packages/org.ticktock.table.dial"
        "${TICKTOCK_TABLE_STAGE_DIR}/plasma/wallpapers/org.ticktock.table.dial")
list(APPEND _stage_commands
    COMMAND ${CMAKE_COMMAND} -E copy_directory "${CMAKE_CURRENT_SOURCE_DIR}/pies" "${TICKTOCK_TABLE_STAGE_DIR}/tick-tock/pies")
add_custom_target(ticktock_table_stage_packages ALL ${_stage_commands}
    COMMENT "Staging the Table packages in ${TICKTOCK_TABLE_STAGE_DIR}")

# The Table's share of the shell package (layout.js and defaults). The shell
# package itself is tick-tock-shell's; these two files go there by pull
# request. Exported so the integration build can check they match.
set(TICKTOCK_TABLE_SHELL_FILES_DIR "${CMAKE_CURRENT_SOURCE_DIR}/shell" CACHE INTERNAL "")
