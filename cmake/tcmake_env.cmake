# tcmake/cmake/tcmake_env.cmake
#
#   Platform detection and platform-specific compiler flags.
#
#   This is the CMake equivalent of tcamake's `tcamake_env`. It inspects the
# host/target platform and produces an INTERFACE target `tcmake::platform`
# that carries platform compile definitions, warning flags and the default
# language standards. Every target created via the tcmake helpers links this
# interface target automatically.
#
#   This file should NOT normally need to be modified other than to add new
# platform profiles.
#
include_guard(GLOBAL)

# Platform identity (mirrors tcamake_env's uname based detection).
set(TCMAKE_PORT_OS         "${CMAKE_SYSTEM_NAME}")
set(TCMAKE_PORT_MACHINE    "${CMAKE_SYSTEM_PROCESSOR}")
set(TCMAKE_PORT_IDENTIFIER "${TCMAKE_PORT_OS}_${TCMAKE_PORT_MACHINE}")
set(TCMAKE_ENV             "${TCMAKE_PORT_IDENTIFIER}")

# Common platform library names, resolved lazily by tcmake_depends.
set(TCMAKE_LIB_PTHREAD "")
set(TCMAKE_LIB_DL      "")
set(TCMAKE_LIB_RT      "")
set(TCMAKE_LIB_SOCKET  "")

if(TARGET tcmake_platform)
    return()
endif()

add_library(tcmake_platform INTERFACE)
add_library(tcmake::platform ALIAS tcmake_platform)

# Apply the default language standards to consumers.
target_compile_features(tcmake_platform INTERFACE
    c_std_${TCMAKE_C_STANDARD}
    cxx_std_${TCMAKE_CXX_STANDARD})

# --------------------------------------------------------------------------
# Per-platform profiles. Each sets a platform define analogous to the
# TCA_PORT_* macros used by tcamake_env, plus a coarse OS define.
# --------------------------------------------------------------------------
set(_tcmake_platform_defs "")

if(CMAKE_SYSTEM_NAME STREQUAL "Linux")
    list(APPEND _tcmake_platform_defs LINUX)
    if(CMAKE_SYSTEM_PROCESSOR MATCHES "x86_64|amd64|AMD64")
        list(APPEND _tcmake_platform_defs TCA_PORT_LINUX_INTEL64)
    elseif(CMAKE_SYSTEM_PROCESSOR MATCHES "i[3-6]86")
        list(APPEND _tcmake_platform_defs TCA_PORT_LINUX_INTEL32)
    elseif(CMAKE_SYSTEM_PROCESSOR MATCHES "aarch64|arm64")
        list(APPEND _tcmake_platform_defs TCA_PORT_LINUX_ARM64)
    else()
        list(APPEND _tcmake_platform_defs TCA_PORT_LINUX)
    endif()
    set(TCMAKE_LIB_DL      "dl")
    set(TCMAKE_LIB_RT      "rt")
    set(TCMAKE_LIB_PTHREAD "pthread")

elseif(CMAKE_SYSTEM_NAME STREQUAL "Darwin")
    list(APPEND _tcmake_platform_defs DARWIN)
    if(CMAKE_SYSTEM_PROCESSOR MATCHES "arm64|aarch64")
        list(APPEND _tcmake_platform_defs TCA_PORT_DARWIN_ARM64)
    else()
        list(APPEND _tcmake_platform_defs TCA_PORT_DARWIN_INTEL64)
    endif()
    set(TCMAKE_LIB_PTHREAD "pthread")

elseif(CMAKE_SYSTEM_NAME STREQUAL "FreeBSD")
    list(APPEND _tcmake_platform_defs FREEBSD TCA_PORT_FREEBSD)
    set(TCMAKE_LIB_PTHREAD "pthread")

elseif(WIN32)
    list(APPEND _tcmake_platform_defs WIN32 TCA_PORT_WINDOWS)
    set(TCMAKE_LIB_SOCKET "ws2_32")

else()
    message(WARNING
        "tcmake: unrecognized platform '${TCMAKE_PORT_IDENTIFIER}'; "
        "using generic defaults.")
endif()

target_compile_definitions(tcmake_platform INTERFACE ${_tcmake_platform_defs})

# --------------------------------------------------------------------------
# Default warning flags. Kept close to tcamake's `-Wall` baseline. Only
# applied for GCC/Clang style front-ends; MSVC gets its own reasonable set.
# --------------------------------------------------------------------------
if(MSVC)
    target_compile_options(tcmake_platform INTERFACE /W3)
else()
    target_compile_options(tcmake_platform INTERFACE -Wall)
endif()

# Promote the resolved names to the includer's scope (include() shares scope).
set(TCMAKE_PLATFORM_DEFINES "${_tcmake_platform_defs}")
