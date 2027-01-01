# SPDX-FileCopyrightText: Tick-Tock contributors
# SPDX-License-Identifier: GPL-2.0-or-later

# Milestone M0 placeholder test: the core reports the project version.
add_executable(table_core_version_test core_version_test.cpp)
target_link_libraries(table_core_version_test PRIVATE TickTock::TableCore)
target_compile_definitions(table_core_version_test PRIVATE EXPECTED_VERSION="${PROJECT_VERSION}")
add_test(NAME tick-tock-table.core.version COMMAND table_core_version_test)

# The Table pie against rule 5.5. With the pie engine in the same build (the
# tick-tock-shell integration build) or installed, the menu document also goes
# through the engine's own reader and layout.
add_executable(table_pie_test table_pie_test.cpp)
target_link_libraries(table_pie_test PRIVATE TickTock::TableCore)
target_include_directories(table_pie_test PRIVATE "${PROJECT_SOURCE_DIR}/src/renderer")
if(NOT TARGET TickTock::PieEngineCore)
    find_package(TickTockPieEngine 0.1 QUIET)
endif()
if(TARGET TickTock::PieEngineCore)
    target_link_libraries(table_pie_test PRIVATE TickTock::PieEngineCore)
    target_compile_definitions(table_pie_test PRIVATE TICKTOCK_WITH_PIEENGINE)
    message(STATUS "tick-tock-table: the Table pie test validates with the pie engine")
endif()
add_test(NAME tick-tock-table.core.table-pie COMMAND table_pie_test)

# The clock-dial wallpaper's hand and tint (rule 5.4).
add_executable(table_clockdial_test clockdial_test.cpp)
target_link_libraries(table_clockdial_test PRIVATE TickTock::TableCore)
add_test(NAME tick-tock-table.core.clockdial COMMAND table_clockdial_test)

# The Table's ambiance volume (rule 1.18).
add_executable(table_ambiance_test ambiance_test.cpp)
target_link_libraries(table_ambiance_test PRIVATE TickTock::TableCore)
add_test(NAME tick-tock-table.core.ambiance COMMAND table_ambiance_test)

# Mirror, Extend and Only this (rule 5.9), and Other screen in the widget pie.
add_executable(table_screens_test screens_test.cpp)
target_link_libraries(table_screens_test PRIVATE TickTock::TableCore)
add_test(NAME tick-tock-table.core.screens COMMAND table_screens_test)

# The animation speed (Plasma's key first) and the overlay's key summon rule.
add_executable(table_animationspeed_test animationspeed_test.cpp)
target_link_libraries(table_animationspeed_test PRIVATE TickTock::TableCore)
add_test(NAME tick-tock-table.core.animationspeed COMMAND table_animationspeed_test)

# The renderer's QML type gives the same document as the core.
if(TICKTOCK_BUILD_RENDERER)
    find_package(Qt6 ${QT_MIN_VERSION} REQUIRED COMPONENTS QuickTest)
    add_executable(table_qml_test qml_test.cpp)
    target_link_libraries(table_qml_test PRIVATE Qt6::QuickTest Qt6::Qml)
    # qml/fakes stands in for Qt Multimedia (AmbianceMedia.qml's player), so
    # these tests need neither it nor sound.
    add_test(NAME tick-tock-table.renderer.qml COMMAND table_qml_test -input "${CMAKE_CURRENT_SOURCE_DIR}/qml"
        -import "${CMAKE_BINARY_DIR}/bin" -import "${CMAKE_CURRENT_SOURCE_DIR}/qml/fakes")
    set_tests_properties(tick-tock-table.renderer.qml PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen")
endif()

# The host translates the pies' fixed labels (audit P-07), against a test
# catalogue built from tests/po with msgfmt, where msgfmt is installed.
find_program(TICKTOCK_MSGFMT msgfmt)
if(TICKTOCK_BUILD_HOST AND TICKTOCK_MSGFMT)
    find_package(KF6 ${KF_MIN_VERSION} REQUIRED COMPONENTS I18n)
    set(_mo "${CMAKE_CURRENT_BINARY_DIR}/locale/de/LC_MESSAGES/tick-tock-table.mo")
    add_custom_command(OUTPUT "${_mo}"
        COMMAND ${CMAKE_COMMAND} -E make_directory "${CMAKE_CURRENT_BINARY_DIR}/locale/de/LC_MESSAGES"
        COMMAND ${TICKTOCK_MSGFMT} -o "${_mo}" "${CMAKE_CURRENT_SOURCE_DIR}/po/de/tick-tock-table.po"
        DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/po/de/tick-tock-table.po")
    add_executable(table_host_i18n_test host_i18n_test.cpp ${PROJECT_SOURCE_DIR}/src/host/qml/tablei18n.cpp ${PROJECT_SOURCE_DIR}/src/host/qml/tablei18n.h "${_mo}")
    set_target_properties(table_host_i18n_test PROPERTIES AUTOMOC ON)
    target_include_directories(table_host_i18n_test PRIVATE ${PROJECT_SOURCE_DIR}/src/host/qml)
    target_link_libraries(table_host_i18n_test PRIVATE TickTock::TableCore Qt6::Core Qt6::Qml KF6::I18n)
    add_test(NAME tick-tock-table.host.i18n COMMAND table_host_i18n_test "${CMAKE_CURRENT_BINARY_DIR}/locale")
    # Skipped (77) where no locale but C and C.UTF-8 is installed: gettext
    # ignores the language it is given in those.
    set_tests_properties(tick-tock-table.host.i18n PROPERTIES SKIP_RETURN_CODE 77)
endif()

# Input kept from the widget overlay's widgets while it closes (rule 5.7).
if(TICKTOCK_BUILD_HOST)
    find_package(Qt6 ${QT_MIN_VERSION} REQUIRED COMPONENTS Quick Test)
    add_executable(table_overlay_shield_test overlay_shield_test.cpp
        ${PROJECT_SOURCE_DIR}/src/host/qml/overlayshield.cpp ${PROJECT_SOURCE_DIR}/src/host/qml/overlayshield.h)
    set_target_properties(table_overlay_shield_test PROPERTIES AUTOMOC ON)
    target_include_directories(table_overlay_shield_test PRIVATE ${PROJECT_SOURCE_DIR}/src/host/qml)
    target_link_libraries(table_overlay_shield_test PRIVATE Qt6::Quick Qt6::Test)
    add_test(NAME tick-tock-table.host.overlay-shield COMMAND table_overlay_shield_test)
    set_tests_properties(tick-tock-table.host.overlay-shield PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen")
endif()

# A finger held on a widget, an app icon or a file (rules 2.17, 2.18).
if(TICKTOCK_BUILD_HOST)
    add_executable(table_widget_hold_test widget_hold_test.cpp
        ${PROJECT_SOURCE_DIR}/src/host/qml/widgetholddrag.cpp ${PROJECT_SOURCE_DIR}/src/host/qml/widgetholddrag.h
        ${PROJECT_SOURCE_DIR}/src/host/qml/tablelog.cpp ${PROJECT_SOURCE_DIR}/src/host/qml/tablelog.h)
    set_target_properties(table_widget_hold_test PROPERTIES AUTOMOC ON)
    target_include_directories(table_widget_hold_test PRIVATE ${PROJECT_SOURCE_DIR}/src/host/qml)
    target_link_libraries(table_widget_hold_test PRIVATE Qt6::Quick Qt6::Test)
    add_test(NAME tick-tock-table.host.widget-hold COMMAND table_widget_hold_test)
    set_tests_properties(tick-tock-table.host.widget-hold PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen")
endif()

# The Table reads Plasma's animation speed through KConfig, live. Run in a
# session bus of its own (dbus-run-session) where there is one: the live step
# needs the change notification; without a bus it skips that step.
if(TICKTOCK_BUILD_HOST)
    find_package(Qt6 ${QT_MIN_VERSION} REQUIRED COMPONENTS Test)
    find_package(KF6 ${KF_MIN_VERSION} REQUIRED COMPONENTS Config)
    find_program(DBUS_RUN_SESSION dbus-run-session)
    add_executable(table_plasmaspeed_test plasmaspeed_test.cpp
        ${PROJECT_SOURCE_DIR}/src/host/qml/plasmaspeed.cpp ${PROJECT_SOURCE_DIR}/src/host/qml/plasmaspeed.h
        ${PROJECT_SOURCE_DIR}/src/host/qml/summonkeyconfig.cpp ${PROJECT_SOURCE_DIR}/src/host/qml/summonkeyconfig.h)
    set_target_properties(table_plasmaspeed_test PROPERTIES AUTOMOC ON)
    target_include_directories(table_plasmaspeed_test PRIVATE ${PROJECT_SOURCE_DIR}/src/host/qml)
    target_link_libraries(table_plasmaspeed_test PRIVATE TickTock::TableCore Qt6::Test KF6::ConfigCore)
    add_test(NAME tick-tock-table.host.plasmaspeed COMMAND ${DBUS_RUN_SESSION} $<TARGET_FILE:table_plasmaspeed_test>)
    if(NOT DBUS_RUN_SESSION)
        set_tests_properties(tick-tock-table.host.plasmaspeed PROPERTIES DISABLED TRUE)
    endif()
endif()

# The exit check, end to end (e2e/test-table.sh): in a headless nested KWin,
# plasmashell loads the Tick-Tock shell package with this project's layout.js
# and defaults; the Table is empty with its overlay, a right-click opens the
# Table pie, a stroke to Widgets lifts the widgets, and a widget installed
# with kpackagetool6 (as the KDE Store installs one) runs on the Table. Needs
# the host layer, kwin_wayland, plasmashell, the engine's and the input
# layer's QML modules and tick-tock-input's fake-input driver in the same
# build: tick-tock-shell's integration build.
find_program(KWIN_WAYLAND_EXECUTABLE kwin_wayland)
find_program(PLASMASHELL_EXECUTABLE plasmashell)
if(TICKTOCK_BUILD_HOST AND KWIN_WAYLAND_EXECUTABLE AND PLASMASHELL_EXECUTABLE
   AND TARGET TickTockPieEngineQml AND TARGET TickTockInputQml AND TARGET TickTockControlsQml
   AND TARGET ticktock-fake-input)
    # org.ticktock.themes is needed too, at run time only: in the shell's
    # build it may be configured after this project (version-pins.txt order).
    # tick-tock-shell stages its shell package in <build>/share at build time.
    set(_shell_package "${CMAKE_BINARY_DIR}/share/plasma/shells/org.ticktock.desktop")
    # Holds org.ticktock.ActivePie as an open pie of another process does.
    find_package(Qt6 ${QT_MIN_VERSION} REQUIRED COMPONENTS DBus)
    add_executable(table-name-holder e2e/name-holder.cpp)
    target_link_libraries(table-name-holder PRIVATE Qt6::DBus)
    add_test(NAME tick-tock-table.e2e.table
        COMMAND sh "${CMAKE_CURRENT_SOURCE_DIR}/e2e/test-table.sh"
            "${CMAKE_BINARY_DIR}/bin"
            "${TICKTOCK_TABLE_STAGE_DIR}"
            "${_shell_package}"
            "${TICKTOCK_TABLE_SHELL_FILES_DIR}"
            "${CMAKE_CURRENT_SOURCE_DIR}/e2e/test-widget"
            $<TARGET_FILE:ticktock-fake-input>
            "$<TARGET_PROPERTY:TickTockInputQml,SOURCE_DIR>/../../data/desktop-release1.json"
            $<TARGET_FILE:table-name-holder>)
    set_tests_properties(tick-tock-table.e2e.table PROPERTIES LABELS e2e TIMEOUT 240)
    # The Table card (rule 5.6): a file dragged from another window onto bare
    # wallpaper adds the card and lands in ~/Desktop.
    # It also checks the clipboard the way plasmashell reads it (KSystemClipboard).
    find_package(KF6GuiAddons REQUIRED)
    add_executable(table-drag-source e2e/drag-source.cpp)
    target_link_libraries(table-drag-source PRIVATE Qt6::Gui KF6::GuiAddons)
    add_test(NAME tick-tock-table.e2e.card
        COMMAND sh "${CMAKE_CURRENT_SOURCE_DIR}/e2e/test-card.sh"
            "${CMAKE_BINARY_DIR}/bin"
            "${TICKTOCK_TABLE_STAGE_DIR}"
            "${_shell_package}"
            "${TICKTOCK_TABLE_SHELL_FILES_DIR}"
            $<TARGET_FILE:table-drag-source>
            $<TARGET_FILE:ticktock-fake-input>
            "$<TARGET_PROPERTY:TickTockInputQml,SOURCE_DIR>/../../data/desktop-release1.json"
            "$<$<TARGET_EXISTS:tick-tock-context-pies>:$<TARGET_FILE:tick-tock-context-pies>>")
    set_tests_properties(tick-tock-table.e2e.card PROPERTIES LABELS e2e TIMEOUT 360)

    # The Table pie on Plasma's own desktop (the maintainer, 2026-12-17): the
    # screen's layout switched to Plasma's Desktop; a right-click on bare
    # desktop, the Menu key and a touch press and hold open the Table pie, and
    # a file icon keeps context pies' file pie.
    add_test(NAME tick-tock-table.e2e.plasma-desktop
        COMMAND sh "${CMAKE_CURRENT_SOURCE_DIR}/e2e/test-plasma-desktop.sh"
            "${CMAKE_BINARY_DIR}/bin"
            "${TICKTOCK_TABLE_STAGE_DIR}"
            "${_shell_package}"
            "${TICKTOCK_TABLE_SHELL_FILES_DIR}"
            $<TARGET_FILE:ticktock-fake-input>
            "$<TARGET_PROPERTY:TickTockInputQml,SOURCE_DIR>/../../data/desktop-release1.json"
            "$<$<TARGET_EXISTS:tick-tock-context-pies>:$<TARGET_FILE:tick-tock-context-pies>>")
    set_tests_properties(tick-tock-table.e2e.plasma-desktop PROPERTIES LABELS e2e TIMEOUT 360)

    # The clock-dial wallpaper (rule 5.4).
    add_test(NAME tick-tock-table.e2e.dial
        COMMAND sh "${CMAKE_CURRENT_SOURCE_DIR}/e2e/test-dial.sh"
            "${CMAKE_BINARY_DIR}/bin"
            "${TICKTOCK_TABLE_STAGE_DIR}"
            "${_shell_package}"
            "${TICKTOCK_TABLE_SHELL_FILES_DIR}"
            "${CMAKE_CURRENT_SOURCE_DIR}/e2e/test-widget"
            $<TARGET_FILE:ticktock-fake-input>
            "$<TARGET_PROPERTY:TickTockInputQml,SOURCE_DIR>/../../data/desktop-release1.json")
    set_tests_properties(tick-tock-table.e2e.dial PROPERTIES LABELS e2e TIMEOUT 240)

    # The ring of desktops and a wallpaper per desktop (rule 5.8).
    add_test(NAME tick-tock-table.e2e.desktops
        COMMAND sh "${CMAKE_CURRENT_SOURCE_DIR}/e2e/test-desktops.sh"
            "${CMAKE_BINARY_DIR}/bin"
            "${TICKTOCK_TABLE_STAGE_DIR}"
            "${_shell_package}"
            "${TICKTOCK_TABLE_SHELL_FILES_DIR}"
            "${CMAKE_CURRENT_SOURCE_DIR}/e2e/test-widget"
            $<TARGET_FILE:ticktock-fake-input>
            "$<TARGET_PROPERTY:TickTockInputQml,SOURCE_DIR>/../../data/desktop-release1.json")
    set_tests_properties(tick-tock-table.e2e.desktops PROPERTIES LABELS e2e TIMEOUT 240)
    # TEMPORARY: ticktock-fake-input with keydown and keyup, until
    # tick-tock-input's driver has them (see e2e/fakeinput.c).
    enable_language(C)
    find_package(Wayland REQUIRED COMPONENTS Client)
    find_package(WaylandScanner REQUIRED)
    find_package(PlasmaWaylandProtocols REQUIRED)
    set(_fake_sources e2e/fakeinput.c)
    ecm_add_wayland_client_protocol(_fake_sources
        PROTOCOL ${PLASMA_WAYLAND_PROTOCOLS_DIR}/fake-input.xml
        BASENAME fake-input)
    add_executable(table-fake-input ${_fake_sources})
    set_target_properties(table-fake-input PROPERTIES AUTOMOC OFF LINKER_LANGUAGE C)
    target_link_libraries(table-fake-input PRIVATE Wayland::Client m)

    # Summoning the overlay (rules 5.2, 5.7, 5.9), with two virtual outputs.
    add_test(NAME tick-tock-table.e2e.summon
        COMMAND sh "${CMAKE_CURRENT_SOURCE_DIR}/e2e/test-summon.sh"
            "${CMAKE_BINARY_DIR}/bin"
            "${TICKTOCK_TABLE_STAGE_DIR}"
            "${_shell_package}"
            "${TICKTOCK_TABLE_SHELL_FILES_DIR}"
            "${CMAKE_CURRENT_SOURCE_DIR}/e2e/test-widget"
            $<TARGET_FILE:table-fake-input>
            "$<TARGET_PROPERTY:TickTockInputQml,SOURCE_DIR>/../../data/desktop-release1.json")
    set_tests_properties(tick-tock-table.e2e.summon PROPERTIES LABELS e2e TIMEOUT 320)

    # A finger held on an app icon, a file and a widget (rules 2.17, 2.18).
    add_test(NAME tick-tock-table.e2e.touch
        COMMAND sh "${CMAKE_CURRENT_SOURCE_DIR}/e2e/test-touch.sh"
            "${CMAKE_BINARY_DIR}/bin"
            "${TICKTOCK_TABLE_STAGE_DIR}"
            "${_shell_package}"
            "${TICKTOCK_TABLE_SHELL_FILES_DIR}"
            "${CMAKE_CURRENT_SOURCE_DIR}/e2e/touch-widget"
            $<TARGET_FILE:ticktock-fake-input>
            "$<TARGET_PROPERTY:TickTockInputQml,SOURCE_DIR>/../../data/desktop-release1.json"
            $<TARGET_FILE:table-fake-input>
            "$<$<TARGET_EXISTS:tick-tock-context-pies>:$<TARGET_FILE:tick-tock-context-pies>>")
    set_tests_properties(tick-tock-table.e2e.touch PROPERTIES LABELS e2e TIMEOUT 320)

    # Preloaded into a process a test crashes on purpose: no core, no DrKonqi.
    add_library(table-no-core MODULE e2e/no-core.c)
    set_target_properties(table-no-core PROPERTIES AUTOMOC OFF LINKER_LANGUAGE C PREFIX "")

    # Crash recovery (plan task 7.2): SIGSEGV on plasmashell, restarted as the
    # unit does; the screens, widgets, Meta+Space and the overlay come back.
    # The crash leaves no core dump and starts no DrKonqi (table-no-core).
    add_test(NAME tick-tock-table.e2e.crash
        COMMAND sh "${CMAKE_CURRENT_SOURCE_DIR}/e2e/test-crash.sh"
            "${CMAKE_BINARY_DIR}/bin"
            "${TICKTOCK_TABLE_STAGE_DIR}"
            "${_shell_package}"
            "${TICKTOCK_TABLE_SHELL_FILES_DIR}"
            "${CMAKE_CURRENT_SOURCE_DIR}/e2e/test-widget"
            $<TARGET_FILE:table-fake-input>
            "$<TARGET_PROPERTY:TickTockInputQml,SOURCE_DIR>/../../data/desktop-release1.json"
            $<TARGET_FILE:table-no-core>)
    set_tests_properties(tick-tock-table.e2e.crash PROPERTIES LABELS e2e TIMEOUT 240)

    # Screen readers (plan task 7.1): the summoned widget overlay on the AT-SPI tree.
    add_test(NAME tick-tock-table.e2e.atspi
        COMMAND sh "${CMAKE_CURRENT_SOURCE_DIR}/e2e/test-atspi.sh"
            "${CMAKE_BINARY_DIR}/bin"
            "${TICKTOCK_TABLE_STAGE_DIR}"
            "${_shell_package}"
            "${TICKTOCK_TABLE_SHELL_FILES_DIR}"
            "${CMAKE_CURRENT_SOURCE_DIR}/e2e/test-widget"
            $<TARGET_FILE:table-fake-input>
            "$<TARGET_PROPERTY:TickTockInputQml,SOURCE_DIR>/../../data/desktop-release1.json")
    set_tests_properties(tick-tock-table.e2e.atspi PROPERTIES LABELS e2e TIMEOUT 240 SKIP_RETURN_CODE 77)

    # ShowTablePieAt (org.ticktock.Table): the home pie's Context slice over the
    # Table, on two outputs at scale 1.25.
    add_test(NAME tick-tock-table.e2e.dbus-pie
        COMMAND sh "${CMAKE_CURRENT_SOURCE_DIR}/e2e/test-dbus-pie.sh"
            "${CMAKE_BINARY_DIR}/bin"
            "${TICKTOCK_TABLE_STAGE_DIR}"
            "${_shell_package}"
            "${TICKTOCK_TABLE_SHELL_FILES_DIR}"
            "${CMAKE_CURRENT_SOURCE_DIR}/e2e/test-widget"
            $<TARGET_FILE:table-fake-input>
            "$<TARGET_PROPERTY:TickTockInputQml,SOURCE_DIR>/../../data/desktop-release1.json"
            $<TARGET_FILE:table-drag-source>)
    set_tests_properties(tick-tock-table.e2e.dbus-pie PROPERTIES LABELS e2e TIMEOUT 240 SKIP_RETURN_CODE 77)

    # A finger's submenus in the Table's own pies: child rings with a PC
    # handheld's rows of the input matrix, node chains with the desktop's.
    # Two virtual outputs, for the Screens pie: needs libkscreen.
    if(TICKTOCK_TABLE_WITH_KSCREEN)
        foreach(_rows handheld desktop)
            add_test(NAME tick-tock-table.e2e.rings-${_rows}
                COMMAND sh "${CMAKE_CURRENT_SOURCE_DIR}/e2e/test-handheld.sh" ${_rows}
                    "${CMAKE_BINARY_DIR}/bin"
                    "${TICKTOCK_TABLE_STAGE_DIR}"
                    "${_shell_package}"
                    "${TICKTOCK_TABLE_SHELL_FILES_DIR}"
                    "${CMAKE_CURRENT_SOURCE_DIR}/e2e/test-widget"
                    $<TARGET_FILE:ticktock-fake-input>
                    "$<TARGET_PROPERTY:TickTockInputQml,SOURCE_DIR>/../../data/desktop-release1.json")
            set_tests_properties(tick-tock-table.e2e.rings-${_rows} PROPERTIES LABELS e2e TIMEOUT 270 SKIP_RETURN_CODE 77)
        endforeach()
    endif()

    # Screens (rule 5.9) and Other screen, with two virtual outputs: needs libkscreen.
    if(TICKTOCK_TABLE_WITH_KSCREEN)
        add_test(NAME tick-tock-table.e2e.screens
            COMMAND sh "${CMAKE_CURRENT_SOURCE_DIR}/e2e/test-screens.sh"
                "${CMAKE_BINARY_DIR}/bin"
                "${TICKTOCK_TABLE_STAGE_DIR}"
                "${_shell_package}"
                "${TICKTOCK_TABLE_SHELL_FILES_DIR}"
                "${CMAKE_CURRENT_SOURCE_DIR}/e2e/test-widget"
                $<TARGET_FILE:ticktock-fake-input>
                "$<TARGET_PROPERTY:TickTockInputQml,SOURCE_DIR>/../../data/desktop-release1.json")
        set_tests_properties(tick-tock-table.e2e.screens PROPERTIES LABELS e2e TIMEOUT 240 SKIP_RETURN_CODE 77)
    else()
        message(STATUS "tick-tock-table: no libkscreen; the screens end-to-end test is skipped")
    endif()
else()
    message(STATUS "tick-tock-table: the end-to-end test needs the host layer, kwin_wayland, plasmashell, "
                   "org.ticktock.pieengine, org.ticktock.input, org.ticktock.controls, org.ticktock.themes and ticktock-fake-input in one build (tick-tock-shell); skipped")
endif()
