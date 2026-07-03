# ------------------------------------------------------------------------
#  tcmake template for a program (executable) sub-project
# ------------------------------------------------------------------------
cmake_minimum_required(VERSION 3.16)

project(mybin LANGUAGES CXX)

# --- custom options (set BEFORE include(tcmake)) ------------------------
# set(TCMAKE_CXX_STANDARD 20)

# --- locate the tcmake build environment --------------------------------
if(NOT DEFINED TCMAKE_HOME)
    if(DEFINED ENV{TCMAKE_HOME})
        set(TCMAKE_HOME "$ENV{TCMAKE_HOME}")
    else()
        get_filename_component(TCMAKE_HOME "${CMAKE_CURRENT_SOURCE_DIR}/../tcmake" ABSOLUTE)
    endif()
endif()
list(APPEND CMAKE_MODULE_PATH "${TCMAKE_HOME}/cmake")

include(tcmake)

# --- declare dependency requirements ------------------------------------
tcmake_require(SOCKET ZLIB)

# --- build the program --------------------------------------------------
tcmake_add_executable(mybin
    SOURCES  src/mysrc.cpp
    INCLUDES include
    INSTALL)

# --- optional documentation ---------------------------------------------
# tcmake_add_docs(DOXYFILE docs/Doxyfile.in)
