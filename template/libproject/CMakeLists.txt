# ------------------------------------------------------------------------
#  tcmake template for a library sub-project
# ------------------------------------------------------------------------
cmake_minimum_required(VERSION 3.16)

project(mylib LANGUAGES CXX VERSION 0.0.1)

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
tcmake_require(PTHREADS LIBDL)

# --- build the library (both static and shared) -------------------------
tcmake_add_library(mylib
    TYPE            BOTH
    SOURCES         src/mylib.cpp
    PUBLIC_INCLUDES include
    VERSION         ${PROJECT_VERSION}
    SOVERSION       0
    INSTALL)

# --- a small test/example program linking the library -------------------
tcmake_add_executable(mylibtest
    SOURCES  src/test.cpp
    INCLUDES include
    LIBS     mylib)

enable_testing()
add_test(NAME mylibtest COMMAND mylibtest)

# --- optional documentation ---------------------------------------------
# tcmake_add_docs(DOXYFILE docs/Doxyfile.in)
