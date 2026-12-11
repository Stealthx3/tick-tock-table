# SPDX-FileCopyrightText: Tick-Tock contributors
# SPDX-License-Identifier: GPL-2.0-or-later

cmake_minimum_required(VERSION 3.24)

project(TickTockTable VERSION 0.1.0 LANGUAGES CXX)

# Minimums: the oldest stack the supported Plasma range can bring (see
# tick-tock-shell/docs/status.md, "Toolchain minimums", an open point).
set(QT_MIN_VERSION "6.8.0")
set(KF_MIN_VERSION "6.13.0")

find_package(ECM ${KF_MIN_VERSION} REQUIRED NO_MODULE)
list(APPEND CMAKE_MODULE_PATH ${ECM_MODULE_PATH})

include(KDEInstallDirs6)
include(KDECompilerSettings NO_POLICY_SCOPE)
# Qt's strict string casts for every target here, tests included, whatever
# settings level ECM is used at: no char array turns into a QString or a
# QUrl unseen, nor a QString into a char array. Directory scope: they do not
# reach the projects beside this one in tick-tock-shell's build.
add_compile_definitions(QT_NO_CAST_FROM_ASCII QT_NO_CAST_TO_ASCII QT_NO_URL_CAST_FROM_STRING)
if(PROJECT_IS_TOP_LEVEL)
    # Global settings (uninstall target, output folders) belong to the top level
    # only; tick-tock-shell includes this project with FetchContent.
    include(KDECMakeSettings)
endif()
include(ECMSetupVersion)
include(ECMQmlModule)
include(CMakePackageConfigHelpers)
include(FeatureSummary)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

option(TICKTOCK_BUILD_RENDERER "Build the renderer layer (QML module on Qt Quick)" ON)
option(TICKTOCK_BUILD_HOST "Build the Plasma host layer where a component has one" ON)

ecm_setup_version(PROJECT
    VARIABLE_PREFIX TICKTOCK_TABLE
    VERSION_HEADER "${CMAKE_CURRENT_BINARY_DIR}/src/core/ticktock_table_version.h"
    PACKAGE_VERSION_FILE "${CMAKE_CURRENT_BINARY_DIR}/TickTockTableConfigVersion.cmake"
    COMPATIBILITY SameMinorVersion
)

# Core layer: C++ standard library only, no Qt GUI and no Plasma.
add_subdirectory(src/core)

# Renderer layer: a QML module on Qt 6 (KDE Frameworks join as they are needed).
if(TICKTOCK_BUILD_RENDERER)
    find_package(Qt6 ${QT_MIN_VERSION} REQUIRED COMPONENTS Core Qml Quick)
    add_subdirectory(src/renderer)
endif()

# Host layer: needs Plasma's own libraries (libplasma (containments and applets) is released with Plasma).
# Off in the Plasma-free CI job, which proves core and renderer need no Plasma.
if(TICKTOCK_BUILD_HOST)
    # PlasmaConfig.cmake (seen on Plasma 6.6) links KF6::ConfigCore without finding
    # it (upstream packaging bug; see docs/status.md), so find KF6Config first.
    find_package(KF6 ${KF_MIN_VERSION} REQUIRED COMPONENTS Config)
    find_package(Plasma 6 REQUIRED)
    add_subdirectory(src/host)
endif()

if(BUILD_TESTING)
    add_subdirectory(tests)
endif()

# Exported, versioned CMake package: find_package(TickTockTable 0.1 REQUIRED)
set(CMAKECONFIG_INSTALL_DIR "${KDE_INSTALL_CMAKEPACKAGEDIR}/TickTockTable")
configure_package_config_file(
    "${CMAKE_CURRENT_SOURCE_DIR}/cmake/TickTockTableConfig.cmake.in"
    "${CMAKE_CURRENT_BINARY_DIR}/TickTockTableConfig.cmake"
    INSTALL_DESTINATION "${CMAKECONFIG_INSTALL_DIR}"
)
install(FILES
    "${CMAKE_CURRENT_BINARY_DIR}/TickTockTableConfig.cmake"
    "${CMAKE_CURRENT_BINARY_DIR}/TickTockTableConfigVersion.cmake"
    DESTINATION "${CMAKECONFIG_INSTALL_DIR}"
)
install(EXPORT TickTockTableTargets
    NAMESPACE TickTock::
    FILE TickTockTableTargets.cmake
    DESTINATION "${CMAKECONFIG_INSTALL_DIR}"
)

if(PROJECT_IS_TOP_LEVEL)
    feature_summary(WHAT ALL INCLUDE_QUIET_PACKAGES FATAL_ON_MISSING_REQUIRED_PACKAGES)
endif()
