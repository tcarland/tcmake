# tcmake/cmake/tcmake.cmake
#
# Copyright(c) 2002-2026 Timothy C. Arland <tcarland@gmail.com>
#
#   A complete CMake build environment for including platform
# dependencies and reusable build rules.
#
# This module is the *entrypoint* of the tcmake framework and is the
# CMake equivalent of tcamake's `tcamake_include`. It should be included
# by a project (or any sub-level) CMakeLists.txt *after* the project()
# command and *after* any custom options have been set.
#
# Typical usage from a sub-project CMakeLists.txt:
#
#   cmake_minimum_required(VERSION 3.16)
#   project(mybin CXX)
#
#   # Locate the tcmake build environment.
#   if(NOT DEFINED TCMAKE_HOME)
#     if(DEFINED ENV{TCMAKE_HOME})
#       set(TCMAKE_HOME "$ENV{TCMAKE_HOME}")
#     else()
#       get_filename_component(TCMAKE_HOME "${CMAKE_CURRENT_SOURCE_DIR}/../tcmake" ABSOLUTE)
#     endif()
#   endif()
#   list(APPEND CMAKE_MODULE_PATH "${TCMAKE_HOME}/cmake")
#
#   include(tcmake)
#
#   # Declare dependency requirements (see cmake/tcmake_depends.cmake).
#   tcmake_require(PTHREADS ZLIB)
#
#   # Declare targets using the tcmake helpers (see cmake/tcmake_rules.cmake).
#   tcmake_add_executable(mybin SOURCES src/mysrc.cpp INCLUDES include)
#
# The framework provides three cooperating modules that this file pulls in:
#
#   tcmake_env      - platform detection and platform specific flags.
#   tcmake_depends  - dependency definitions (the site-customizable file).
#   tcmake_rules    - reusable helper functions to declare libs/binaries.
#
include_guard(GLOBAL)

set(TCMAKE_VERSION "v26.12.02")

# --------------------------------------------------------------------------
# Resolve TCMAKE_HOME: the root of this build environment. It is the parent
# directory of the folder containing this module (i.e. the repo root).
# --------------------------------------------------------------------------
if(NOT DEFINED TCMAKE_HOME)
    get_filename_component(TCMAKE_HOME "${CMAKE_CURRENT_LIST_DIR}/.." ABSOLUTE)
endif()

# --------------------------------------------------------------------------
# Resolve TCMAKE_PROJECT: the encompassing *workspace* root that may contain
# many sub-projects/repositories. In-workspace dependencies are resolved
# relative to this path. Falls back to the parent of TCMAKE_HOME.
# --------------------------------------------------------------------------
if(NOT DEFINED TCMAKE_PROJECT)
    if(DEFINED ENV{TCMAKE_PROJECT})
        set(TCMAKE_PROJECT "$ENV{TCMAKE_PROJECT}")
    else()
        # Anchor the workspace root on the *consuming* project rather than on
        # tcmake's own location. Sibling source repositories (tcanetpp, ...)
        # live next to the top-level project, which is not necessarily a
        # sibling of tcmake (e.g. when TCMAKE_HOME points at a shared install).
        get_filename_component(TCMAKE_PROJECT "${CMAKE_SOURCE_DIR}/.." ABSOLUTE)
    endif()
endif()

# Make sure the tcmake modules are always resolvable by name.
if(NOT "${TCMAKE_HOME}/cmake" IN_LIST CMAKE_MODULE_PATH)
    list(APPEND CMAKE_MODULE_PATH "${TCMAKE_HOME}/cmake")
endif()

# --------------------------------------------------------------------------
# Standard install prefix hook. Honor TCMAKE_PREFIX (env or cache) similar to
# tcamake's TCMAKE_PREFIX used by the install targets.
# --------------------------------------------------------------------------
if(DEFINED ENV{TCMAKE_PREFIX} AND NOT CMAKE_INSTALL_PREFIX_INITIALIZED_TO_DEFAULT)
    # user-provided prefix already wins; nothing to do
elseif(DEFINED ENV{TCMAKE_PREFIX} AND CMAKE_INSTALL_PREFIX_INITIALIZED_TO_DEFAULT)
    set(CMAKE_INSTALL_PREFIX "$ENV{TCMAKE_PREFIX}" CACHE PATH "tcmake install prefix" FORCE)
endif()

# --------------------------------------------------------------------------
# Sensible defaults. These may be overridden by the including project prior
# to `include(tcmake)`.
# --------------------------------------------------------------------------
if(NOT CMAKE_BUILD_TYPE AND NOT CMAKE_CONFIGURATION_TYPES)
    set(CMAKE_BUILD_TYPE "Release" CACHE STRING
        "Build type: Debug Release RelWithDebInfo MinSizeRel" FORCE)
endif()

# Default language standards (override before include(tcmake) if desired).
if(NOT DEFINED TCMAKE_C_STANDARD)
    set(TCMAKE_C_STANDARD 11)
endif()
if(NOT DEFINED TCMAKE_CXX_STANDARD)
    set(TCMAKE_CXX_STANDARD 17)
endif()

# Export compile_commands.json for tooling/IDE integration by default.
set(CMAKE_EXPORT_COMPILE_COMMANDS ON CACHE BOOL "" FORCE)

# Position independent code by default so static objects can feed shared libs.
set(CMAKE_POSITION_INDEPENDENT_CODE ON)

# Enable CTest at the top-level so tests declared in any sub-project are
# discoverable from the workspace build root.
if(CMAKE_SOURCE_DIR STREQUAL CMAKE_CURRENT_SOURCE_DIR)
    enable_testing()
endif()

# Global accumulator of requested dependency features (see tcmake_require).
get_property(_tcmake_feats GLOBAL PROPERTY TCMAKE_REQUIRED_FEATURES SET)
if(NOT _tcmake_feats)
    set_property(GLOBAL PROPERTY TCMAKE_REQUIRED_FEATURES "")
endif()

# --------------------------------------------------------------------------
# Pull in the cooperating modules. Order matters: env defines the platform
# interface target, depends defines tcmake_require, rules defines the helper
# functions that consume both.
# --------------------------------------------------------------------------
include(tcmake_env)
include(tcmake_depends)
include(tcmake_rules)

message(STATUS "tcmake ${TCMAKE_VERSION} :: HOME=${TCMAKE_HOME}")
message(STATUS "tcmake ${TCMAKE_VERSION} :: PROJECT=${TCMAKE_PROJECT}")
message(STATUS "tcmake ${TCMAKE_VERSION} :: PLATFORM=${TCMAKE_PORT_IDENTIFIER}")
