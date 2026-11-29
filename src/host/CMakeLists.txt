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

# The Table and the widget overlay: two Plasma containment packages, pure QML.
# They import org.ticktock.table (this project's renderer), org.ticktock.pieengine
# and org.ticktock.input at run time.
find_package(KF6 ${KF_MIN_VERSION} REQUIRED COMPONENTS Package)
set(TICKTOCK_TABLE_PACKAGES org.ticktock.table org.ticktock.table.overlay)
foreach(_pkg IN LISTS TICKTOCK_TABLE_PACKAGES)
    kpackage_install_package(packages/${_pkg} ${_pkg} plasmoids plasma)
endforeach()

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
add_custom_target(ticktock_table_stage_packages ALL ${_stage_commands}
    COMMENT "Staging the Table packages in ${TICKTOCK_TABLE_STAGE_DIR}")

# The Table's share of the shell package (layout.js and defaults). The shell
# package itself is tick-tock-shell's; these two files go there by pull
# request. Exported so the integration build can check they match.
set(TICKTOCK_TABLE_SHELL_FILES_DIR "${CMAKE_CURRENT_SOURCE_DIR}/shell" CACHE INTERNAL "")
