# ------------------------------------------------------------------------
#  Top-level workspace CMakeLists.txt
#
#  This is the encompassing "Project" (workspace) that may aggregate many
#  sub-projects/repositories that share the tcmake build environment.
#
#  Layout expected alongside this file:
#     <workspace>/
#       tcmake/          <- this build environment (TCMAKE_HOME)
#       common/          <- an example shared library sub-project
#       project/         <- an example program sub-project
#
#  Configure & build (out-of-source):
#     cmake -S . -B build
#     cmake --build build -j
# ------------------------------------------------------------------------
cmake_minimum_required(VERSION 3.16)

project(workspace LANGUAGES C CXX)

# Locate the tcmake build environment and make it available to every
# sub-project via TCMAKE_HOME / TCMAKE_PROJECT.
if(NOT DEFINED TCMAKE_HOME)
    if(DEFINED ENV{TCMAKE_HOME})
        set(TCMAKE_HOME "$ENV{TCMAKE_HOME}")
    else()
        get_filename_component(TCMAKE_HOME "${CMAKE_CURRENT_SOURCE_DIR}/tcmake" ABSOLUTE)
    endif()
endif()
set(TCMAKE_PROJECT "${CMAKE_CURRENT_SOURCE_DIR}" CACHE PATH "tcmake workspace root")
list(APPEND CMAKE_MODULE_PATH "${TCMAKE_HOME}/cmake")

include(tcmake)

# Add sub-projects in dependency order (most-depended-upon first).
# add_subdirectory(common)
# add_subdirectory(project)
