# tcmake/cmake/tcmake_depends.cmake
#
#   Dependency definitions.
#
#   This is the CMake equivalent of tcamake's `tcamake_depends` and is the
# file that is typically site-customized for internal projects and their
# dependencies.
#
#   Dependencies are requested by name via `tcmake_require(<FEATURE>...)`
# (analogous to tcamake's `NEED_XXX = 1` flags). The requested features are
# accumulated globally and applied to every target created through the
# tcmake_add_* helpers. Per-target requirements may also be passed directly
# to those helpers via their REQUIRES argument.
#
#   In-workspace (sibling repository) libraries are resolved relative to
# TCMAKE_PROJECT; system libraries are resolved via find_package / the
# platform linker. To add a new dependency, extend `_tcmake_apply_feature`
# below (or use tcmake_workspace_library for a sibling source library).
#
include_guard(GLOBAL)

# --------------------------------------------------------------------------
# tcmake_require(<FEATURE>...)
#   Records one or more dependency feature names to be applied to all
#   subsequently declared tcmake targets. Names are case-insensitive and
#   de-duplicated. Equivalent to setting NEED_XXX in a tcamake Makefile.
# --------------------------------------------------------------------------
function(tcmake_require)
    get_property(_feats GLOBAL PROPERTY TCMAKE_REQUIRED_FEATURES)
    foreach(_f IN LISTS ARGV)
        string(TOUPPER "${_f}" _F)
        list(APPEND _feats "${_F}")
    endforeach()
    list(REMOVE_DUPLICATES _feats)
    set_property(GLOBAL PROPERTY TCMAKE_REQUIRED_FEATURES "${_feats}")
endfunction()

# --------------------------------------------------------------------------
# tcmake_workspace_library(NAME <name>
#                          [LIB <linkname>]
#                          [SUBDIR <relpath>]        # default: <name>
#                          [INCLUDE_SUBDIR <relpath>] # default: include
#                          [SYSTEM_INCLUDE <relpath>]
#                          [DEPENDS <feature>...])
#
#   Registers an in-workspace (sibling repository) source library so that it
#   can be requested as a feature. Resolves includes/link dirs relative to
#   TCMAKE_PROJECT when the sibling exists, otherwise falls back to the
#   system prefix. This mirrors the NEED_TCANETPP / NEED_TCAXMLPP idioms in
#   tcamake_depends.
#
#   DEPENDS lists features the library itself needs (other workspace
#   libraries or built-ins such as LIBCURL). They are applied right after
#   the library, so static archives link in the right order, and consumers
#   only need to request the library.
#
#   Example:
#     tcmake_workspace_library(NAME tcanetpp LIB tcanetpp)
#     tcmake_require(TCANETPP)
# --------------------------------------------------------------------------
function(tcmake_workspace_library)
    cmake_parse_arguments(WL "" "NAME;LIB;SUBDIR;INCLUDE_SUBDIR;SYSTEM_INCLUDE" "DEPENDS" ${ARGN})
    if(NOT WL_NAME)
        message(FATAL_ERROR "tcmake_workspace_library: NAME is required")
    endif()
    if(NOT WL_LIB)
        set(WL_LIB "${WL_NAME}")
    endif()
    if(NOT WL_SUBDIR)
        set(WL_SUBDIR "${WL_NAME}")
    endif()
    if(NOT WL_INCLUDE_SUBDIR)
        set(WL_INCLUDE_SUBDIR "include")
    endif()
    if(NOT WL_SYSTEM_INCLUDE)
        set(WL_SYSTEM_INCLUDE "${WL_NAME}")
    endif()

    string(TOUPPER "${WL_NAME}" _KEY)
    set_property(GLOBAL PROPERTY "TCMAKE_WSLIB_${_KEY}_LIB"     "${WL_LIB}")
    set_property(GLOBAL PROPERTY "TCMAKE_WSLIB_${_KEY}_SUBDIR"  "${WL_SUBDIR}")
    set_property(GLOBAL PROPERTY "TCMAKE_WSLIB_${_KEY}_INCSUB"  "${WL_INCLUDE_SUBDIR}")
    set_property(GLOBAL PROPERTY "TCMAKE_WSLIB_${_KEY}_SYSINC"  "${WL_SYSTEM_INCLUDE}")
    set_property(GLOBAL PROPERTY "TCMAKE_WSLIB_${_KEY}_DEPENDS" "${WL_DEPENDS}")
    set_property(GLOBAL PROPERTY "TCMAKE_WSLIB_${_KEY}_DEFINED" TRUE)
endfunction()

# --------------------------------------------------------------------------
# _tcmake_apply_workspace_library(<target> <KEY> <scope>)
#   Internal. Applies a previously registered workspace library to a target.
# --------------------------------------------------------------------------
function(_tcmake_apply_workspace_library target KEY scope)
    get_property(_lib    GLOBAL PROPERTY "TCMAKE_WSLIB_${KEY}_LIB")
    get_property(_subdir GLOBAL PROPERTY "TCMAKE_WSLIB_${KEY}_SUBDIR")
    get_property(_incsub GLOBAL PROPERTY "TCMAKE_WSLIB_${KEY}_INCSUB")
    get_property(_sysinc GLOBAL PROPERTY "TCMAKE_WSLIB_${KEY}_SYSINC")
    get_property(_deps   GLOBAL PROPERTY "TCMAKE_WSLIB_${KEY}_DEPENDS")

    # Candidate workspace roots to search for the sibling repository, in
    # priority order. The consuming project's own location is the most
    # reliable anchor for locating sibling source repositories, so search it
    # alongside the tcmake-derived TCMAKE_PROJECT before giving up to /usr.
    set(_roots
        "${TCMAKE_PROJECT}"
        "${CMAKE_SOURCE_DIR}/.."
        "${PROJECT_SOURCE_DIR}/..")
    list(REMOVE_DUPLICATES _roots)

    set(_home "")
    foreach(_root IN LISTS _roots)
        get_filename_component(_cand "${_root}/${_subdir}" ABSOLUTE)
        if(EXISTS "${_cand}")
            set(_home "${_cand}")
            break()
        endif()
    endforeach()

    if(_home)
        target_include_directories(${target} ${scope} "${_home}/${_incsub}")
        target_link_directories(${target} ${scope} "${_home}/lib" "${_home}/build/lib")
        message(STATUS "tcmake: workspace library '${_lib}' -> ${_home}/${_incsub}")
    else()
        message(WARNING
            "tcmake: workspace library '${_lib}' not found under any of "
            "[${_roots}]; falling back to /usr/include/${_sysinc}. Set "
            "TCMAKE_PROJECT to your workspace root if this is unintended.")
        target_include_directories(${target} ${scope} "/usr/include/${_sysinc}")
    endif()
    target_link_libraries(${target} ${scope} "${_lib}")

    # The library's own dependencies, linked after it (static link order).
    foreach(_dep IN LISTS _deps)
        _tcmake_apply_feature(${target} "${_dep}" ${scope})
    endforeach()
endfunction()

# --------------------------------------------------------------------------
# _tcmake_apply_feature(<target> <FEATURE> <scope>)
#   Internal. Resolves a single dependency feature onto a target. This is the
#   heart of the dependency system and the primary place to customize.
# --------------------------------------------------------------------------
function(_tcmake_apply_feature target feature scope)
    string(TOUPPER "${feature}" F)

    # ---- Threads / pthreads -------------------------------------------
    if(F STREQUAL "PTHREADS")
        set(THREADS_PREFER_PTHREAD_FLAG ON)
        find_package(Threads REQUIRED)
        target_link_libraries(${target} ${scope} Threads::Threads)
        target_compile_definitions(${target} ${scope}
            _THREAD_SAFE _REENTRANT _PTHREADS _GNU_SOURCE PTHREADS)

    # ---- dynamic loader ------------------------------------------------
    elseif(F STREQUAL "LIBDL")
        if(TCMAKE_LIB_DL)
            target_link_libraries(${target} ${scope} ${TCMAKE_LIB_DL})
        endif()

    # ---- realtime ------------------------------------------------------
    elseif(F STREQUAL "LIBRT")
        if(TCMAKE_LIB_RT)
            target_link_libraries(${target} ${scope} ${TCMAKE_LIB_RT})
        endif()
        target_compile_definitions(${target} ${scope} USE_LIBRT)

    # ---- BSD sockets ---------------------------------------------------
    elseif(F STREQUAL "SOCKET")
        if(TCMAKE_LIB_SOCKET)
            target_link_libraries(${target} ${scope} ${TCMAKE_LIB_SOCKET})
        endif()

    # ---- zlib ----------------------------------------------------------
    elseif(F STREQUAL "ZLIB")
        find_package(ZLIB REQUIRED)
        target_link_libraries(${target} ${scope} ZLIB::ZLIB)

    elseif(F STREQUAL "LZ4")
        target_link_libraries(${target} ${scope} lz4)

    elseif(F STREQUAL "LZMA")
        target_link_libraries(${target} ${scope} lzma)

    elseif(F STREQUAL "ZSTD")
        target_link_libraries(${target} ${scope} zstd)
        
    # ---- openssl -------------------------------------------------------
    elseif(F STREQUAL "OPENSSL")
        find_package(OpenSSL REQUIRED)
        target_link_libraries(${target} ${scope} OpenSSL::SSL OpenSSL::Crypto)
        target_compile_definitions(${target} ${scope} WITH_OPENSSL)

    # ---- curl ----------------------------------------------------------
    elseif(F STREQUAL "LIBCURL")
        find_package(CURL REQUIRED)
        target_link_libraries(${target} ${scope} CURL::libcurl)

    # ---- libxml2 -------------------------------------------------------
    elseif(F STREQUAL "LIBXML2")
        find_package(LibXml2 REQUIRED)
        target_link_libraries(${target} ${scope} LibXml2::LibXml2)

    # ---- pcap ----------------------------------------------------------
    elseif(F STREQUAL "LIBPCAP")
        target_link_libraries(${target} ${scope} pcap)

    # ---- ncurses / panel ----------------------------------------------
    elseif(F STREQUAL "NCURSES" OR F STREQUAL "LIBPANEL")
        find_package(Curses)
        if(Curses_FOUND)
            target_include_directories(${target} ${scope} ${CURSES_INCLUDE_DIRS})
        endif()
        target_link_libraries(${target} ${scope} panel ncurses)

    # ---- mysql client --------------------------------------------------
    elseif(F STREQUAL "MYSQL")
        target_include_directories(${target} ${scope} /usr/include/mysql)
        target_link_libraries(${target} ${scope} mysqlclient)
        target_compile_definitions(${target} ${scope} USE_MYSQL)

    # ---- postgres (libpqxx) -------------------------------------------
    elseif(F STREQUAL "LIBPQXX")
        target_link_libraries(${target} ${scope} pqxx pq)
        target_compile_definitions(${target} ${scope} USE_POSTGRESQL)

    # ---- net-snmp ------------------------------------------------------
    elseif(F STREQUAL "NET_SNMP")
        target_include_directories(${target} ${scope} /usr/include/net-snmp)
        target_link_libraries(${target} ${scope} netsnmp crypto)

    # ---- librdkafka (c++) ---------------------------------------------
    elseif(F STREQUAL "RDKAFKA")
        target_link_libraries(${target} ${scope} rdkafka++ rdkafka sasl2 zstd)
        target_compile_definitions(${target} ${scope} RDKAFKA)

    # ---- taglib (via pkg-config) --------------------------------------
    elseif(F STREQUAL "TAGLIB")
        find_package(PkgConfig REQUIRED)
        pkg_check_modules(TAGLIB REQUIRED IMPORTED_TARGET taglib)
        target_link_libraries(${target} ${scope} PkgConfig::TAGLIB)

    else()
        # Fall back to a registered in-workspace source library.
        get_property(_isws GLOBAL PROPERTY "TCMAKE_WSLIB_${F}_DEFINED")
        if(_isws)
            _tcmake_apply_workspace_library(${target} ${F} ${scope})
        else()
            message(FATAL_ERROR
                "tcmake: unknown dependency feature '${feature}'. "
                "Add it to _tcmake_apply_feature in tcmake_depends.cmake or "
                "register it with tcmake_workspace_library().")
        endif()
    endif()

    # ---- libmagic (via pkg-config) -----------------------------------
    elseif(F STREQUAL "LIBMAGIC")
        find_package(PkgConfig REQUIRED)
        pkg_check_modules(LIBMAGIC REQUIRED IMPORTED_TARGET LIBMAGIC)
        target_link_libraries(${target} ${scope} PkgConfig::LIBMAGIC)

    else()
        get_property(_isws GLOBAL PROPERTY "TCMAKE_WSLIB_${F}_DEFINED")
        if(_isws)
            _tcmake_apply_workspace_library(${target} ${F} ${scope})
        else()
            message(FATAL_ERROR
                "tcmake: unknown dependency feature '${feature}'. "
                "Add it to _tcmake_apply_feature in tcmake_depends.cmake or "
                "register it with tcmake_workspace_library().")
        endif()
    endif()
endfunction()

# --------------------------------------------------------------------------
# tcmake_apply_requirements(<target> [PRIVATE|PUBLIC|INTERFACE] [EXTRA <f>...])
#   Applies the globally accumulated requirements plus any EXTRA per-target
#   features to a target. Called automatically by the tcmake_add_* helpers.
# --------------------------------------------------------------------------
function(tcmake_apply_requirements target)
    cmake_parse_arguments(AR "PRIVATE;PUBLIC;INTERFACE" "" "EXTRA" ${ARGN})
    set(_scope PRIVATE)
    if(AR_PUBLIC)
        set(_scope PUBLIC)
    elseif(AR_INTERFACE)
        set(_scope INTERFACE)
    endif()

    get_property(_feats GLOBAL PROPERTY TCMAKE_REQUIRED_FEATURES)
    if(AR_EXTRA)
        list(APPEND _feats ${AR_EXTRA})
    endif()
    list(REMOVE_DUPLICATES _feats)

    foreach(_f IN LISTS _feats)
        if(_f)
            _tcmake_apply_feature(${target} "${_f}" ${_scope})
        endif()
    endforeach()
endfunction()

# --------------------------------------------------------------------------
#   Register site/in-workspace libraries below. These mirror the NEED_TCA*
# blocks in tcamake_depends. They are inert until requested via
# tcmake_require(<NAME>). Uncomment / edit as needed for your workspace.
# --------------------------------------------------------------------------
tcmake_workspace_library(NAME tcanetpp LIB tcanetpp)
tcmake_workspace_library(NAME tcajson  LIB tcajson)
tcmake_workspace_library(NAME tcaxmlpp LIB tcaxmlpp)
tcmake_workspace_library(NAME tcasqlpp LIB tcasqlpp)
tcmake_workspace_library(NAME hexes    LIB hexes    SUBDIR libhexes)
tcmake_workspace_library(NAME trinocpp LIB trino-query SUBDIR trino-cpp SYSTEM_INCLUDE trinoquery
                         DEPENDS TCAJSON LIBCURL)
