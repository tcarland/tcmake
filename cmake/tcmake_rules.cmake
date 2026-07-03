# tcmake/cmake/tcmake_rules.cmake
#
#   Reusable build helper functions.
#
#   This is the CMake equivalent of tcamake's `tcamake_autodepend`. It
# provides the make-rule helpers (make-cxxbin-rule, make-lib-rule,
# make-so-rule, ...) as CMake functions that create targets with the
# platform interface and accumulated dependency requirements applied.
#
#   This file should NOT normally need to be modified.
#
include_guard(GLOBAL)

# --------------------------------------------------------------------------
# _tcmake_finalize_target(<target> <scope>
#                         [INCLUDES ...] [SYSTEM_INCLUDES ...]
#                         [DEFINES ...] [OPTIONS ...]
#                         [LIBS ...] [REQUIRES ...])
#   Internal. Applies includes/defines/options/libs, the platform interface
#   target and dependency requirements to an already-created target.
# --------------------------------------------------------------------------
function(_tcmake_finalize_target target scope)
    cmake_parse_arguments(FT ""
        ""
        "INCLUDES;SYSTEM_INCLUDES;DEFINES;OPTIONS;LIBS;REQUIRES" ${ARGN})

    target_link_libraries(${target} ${scope} tcmake::platform)

    if(FT_INCLUDES)
        target_include_directories(${target} ${scope} ${FT_INCLUDES})
    endif()
    if(FT_SYSTEM_INCLUDES)
        target_include_directories(${target} SYSTEM ${scope} ${FT_SYSTEM_INCLUDES})
    endif()
    if(FT_DEFINES)
        target_compile_definitions(${target} ${scope} ${FT_DEFINES})
    endif()
    if(FT_OPTIONS)
        target_compile_options(${target} ${scope} ${FT_OPTIONS})
    endif()
    if(FT_LIBS)
        target_link_libraries(${target} ${scope} ${FT_LIBS})
    endif()

    if(scope STREQUAL "INTERFACE")
        tcmake_apply_requirements(${target} INTERFACE EXTRA ${FT_REQUIRES})
    elseif(scope STREQUAL "PUBLIC")
        tcmake_apply_requirements(${target} PUBLIC EXTRA ${FT_REQUIRES})
    else()
        tcmake_apply_requirements(${target} PRIVATE EXTRA ${FT_REQUIRES})
    endif()
endfunction()

# --------------------------------------------------------------------------
# tcmake_add_executable(<name>
#     SOURCES <src>...
#     [INCLUDES <dir>...] [SYSTEM_INCLUDES <dir>...]
#     [DEFINES <def>...]  [OPTIONS <flag>...]
#     [LIBS <lib>...]     [REQUIRES <feature>...]
#     [INSTALL])
#
#   Declares a C/C++ program. Equivalent to tcamake's make-cxxbin-rule /
#   make-cbin-rule plus the T_TARGETS / TXX_TARGETS link rules.
# --------------------------------------------------------------------------
function(tcmake_add_executable name)
    cmake_parse_arguments(EX "INSTALL"
        ""
        "SOURCES;INCLUDES;SYSTEM_INCLUDES;DEFINES;OPTIONS;LIBS;REQUIRES" ${ARGN})
    if(NOT EX_SOURCES)
        message(FATAL_ERROR "tcmake_add_executable(${name}): SOURCES is required")
    endif()

    add_executable(${name} ${EX_SOURCES})
    _tcmake_finalize_target(${name} PRIVATE
        INCLUDES        ${EX_INCLUDES}
        SYSTEM_INCLUDES ${EX_SYSTEM_INCLUDES}
        DEFINES         ${EX_DEFINES}
        OPTIONS         ${EX_OPTIONS}
        LIBS            ${EX_LIBS}
        REQUIRES        ${EX_REQUIRES})

    if(EX_INSTALL)
        install(TARGETS ${name} RUNTIME DESTINATION bin)
    endif()
endfunction()

# --------------------------------------------------------------------------
# tcmake_add_library(<name>
#     SOURCES <src>...
#     [TYPE STATIC|SHARED|BOTH]         # default: STATIC
#     [PUBLIC_INCLUDES <dir>...]        # propagated to consumers
#     [PRIVATE_INCLUDES <dir>...]
#     [SYSTEM_INCLUDES <dir>...]
#     [DEFINES <def>...] [OPTIONS <flag>...]
#     [LIBS <lib>...]    [REQUIRES <feature>...]
#     [VERSION <x.y.z>]  [SOVERSION <n>]
#     [INSTALL] [EXPORT])
#
#   Declares a library. Equivalent to tcamake's make-lib-rule (static ar) and
#   make-so-rule (shared) plus the L_TARGET handling. When TYPE is BOTH, two
#   targets are produced: <name> (static) and <name>_shared (shared).
# --------------------------------------------------------------------------
function(tcmake_add_library name)
    cmake_parse_arguments(LIB "INSTALL;EXPORT"
        "TYPE;VERSION;SOVERSION"
        "SOURCES;PUBLIC_INCLUDES;PRIVATE_INCLUDES;SYSTEM_INCLUDES;DEFINES;OPTIONS;LIBS;REQUIRES"
        ${ARGN})
    if(NOT LIB_SOURCES)
        message(FATAL_ERROR "tcmake_add_library(${name}): SOURCES is required")
    endif()
    if(NOT LIB_TYPE)
        set(LIB_TYPE "STATIC")
    endif()

    set(_targets "")
    if(LIB_TYPE STREQUAL "BOTH")
        add_library(${name} STATIC ${LIB_SOURCES})
        add_library(${name}_shared SHARED ${LIB_SOURCES})
        set_target_properties(${name}_shared PROPERTIES OUTPUT_NAME ${name})
        list(APPEND _targets ${name} ${name}_shared)
    elseif(LIB_TYPE STREQUAL "SHARED")
        add_library(${name} SHARED ${LIB_SOURCES})
        list(APPEND _targets ${name})
    elseif(LIB_TYPE STREQUAL "STATIC")
        add_library(${name} STATIC ${LIB_SOURCES})
        list(APPEND _targets ${name})
    else()
        message(FATAL_ERROR "tcmake_add_library(${name}): invalid TYPE '${LIB_TYPE}'")
    endif()

    foreach(_t IN LISTS _targets)
        _tcmake_finalize_target(${_t} PRIVATE
            INCLUDES        ${LIB_PRIVATE_INCLUDES}
            SYSTEM_INCLUDES ${LIB_SYSTEM_INCLUDES}
            DEFINES         ${LIB_DEFINES}
            OPTIONS         ${LIB_OPTIONS}
            LIBS            ${LIB_LIBS}
            REQUIRES        ${LIB_REQUIRES})
        if(LIB_PUBLIC_INCLUDES)
            target_include_directories(${_t} PUBLIC ${LIB_PUBLIC_INCLUDES})
        endif()
        if(LIB_VERSION)
            set_target_properties(${_t} PROPERTIES VERSION "${LIB_VERSION}")
        endif()
        if(LIB_SOVERSION)
            set_target_properties(${_t} PROPERTIES SOVERSION "${LIB_SOVERSION}")
        endif()
    endforeach()

    if(LIB_INSTALL)
        set(_export_args "")
        if(LIB_EXPORT)
            set(_export_args EXPORT ${name}Targets)
        endif()
        install(TARGETS ${_targets} ${_export_args}
            ARCHIVE DESTINATION lib
            LIBRARY DESTINATION lib
            RUNTIME DESTINATION bin)
        if(LIB_PUBLIC_INCLUDES)
            foreach(_inc IN LISTS LIB_PUBLIC_INCLUDES)
                install(DIRECTORY "${_inc}/" DESTINATION "include/${name}")
            endforeach()
        endif()
    endif()
endfunction()

# --------------------------------------------------------------------------
# tcmake_add_docs([TARGET <name>] [DOXYFILE <path>] [ALL])
#   Optional Doxygen documentation target. No-op with a warning if Doxygen is
#   not available. Equivalent to the docs/ Makefile targets in tcamake.
# --------------------------------------------------------------------------
function(tcmake_add_docs)
    cmake_parse_arguments(DOC "ALL" "TARGET;DOXYFILE" "" ${ARGN})
    if(NOT DOC_TARGET)
        set(DOC_TARGET "docs")
    endif()

    find_package(Doxygen QUIET)
    if(NOT DOXYGEN_FOUND)
        message(STATUS "tcmake: doxygen not found; docs target '${DOC_TARGET}' disabled.")
        return()
    endif()

    if(DOC_DOXYFILE)
        set(_out "${CMAKE_CURRENT_BINARY_DIR}/Doxyfile")
        configure_file("${DOC_DOXYFILE}" "${_out}" @ONLY)
        set(_all "")
        if(DOC_ALL)
            set(_all ALL)
        endif()
        add_custom_target(${DOC_TARGET} ${_all}
            COMMAND ${DOXYGEN_EXECUTABLE} "${_out}"
            WORKING_DIRECTORY ${CMAKE_CURRENT_SOURCE_DIR}
            COMMENT "Generating API documentation with Doxygen"
            VERBATIM)
    else()
        doxygen_add_docs(${DOC_TARGET} ${CMAKE_CURRENT_SOURCE_DIR}
            COMMENT "Generating API documentation with Doxygen")
    endif()
endfunction()
