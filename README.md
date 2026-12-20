tcmake
=======

Author:  Timothy C. Arland <tcarland at gmail dot com> <br>
Version: v26.12.20


## Overview

**tcmake** is a CMake build environment for code projects. It is the
CMake-based counterpart to *tcamake* (a GNU make wrapper). Rather than
implementing its own build tool, it wraps and standardizes the use of
CMake, providing preset platform-specific dependencies, flags, and reusable
build rules shared across many projects.

The goal is to provide a clean and consistent method of managing large
projects with sub-project dependencies through a common set of CMake
modules, which keeps individual project `CMakeLists.txt` files small and
declarative.

**tcmake** provides an *include* hierarchy of CMake modules that define the
platform environment, the dependencies, and the build rules used by the
projects within the build system.


## Layout (TCMAKE_PROJECT)

The build environment is organized around an encompassing root directory
referred to as the *Project* directory or `TCMAKE_PROJECT`. This can be
thought of as a *workspace* that may contain many sub-projects or
repositories with dependencies between them.

An instance of the *tcmake* environment should exist at the workspace level
(commonly as a `tcmake/` sub-directory) or otherwise be located via
`TCMAKE_HOME`.

Each sub-project refers to the build system via `TCMAKE_HOME`, adds
`${TCMAKE_HOME}/cmake` to its `CMAKE_MODULE_PATH`, and then calls
`include(tcmake)`. The include must occur **after** `project()` and after
any custom option overrides (such as `TCMAKE_CXX_STANDARD`).

```
<workspace>/                 # TCMAKE_PROJECT
  tcmake/                    # TCMAKE_HOME  (this repository)
    cmake/
    bin/
    template/
  common/                    # a sub-project (e.g. a library)
  project/                   # a sub-project (e.g. a program)
  CMakeLists.txt             # optional top-level aggregator
```


## Usage

A minimal sub-project `CMakeLists.txt`:

```cmake
cmake_minimum_required(VERSION 3.16)
project(mybin CXX)

# Locate the tcmake build environment.
if(NOT DEFINED TCMAKE_HOME)
    if(DEFINED ENV{TCMAKE_HOME})
        set(TCMAKE_HOME "$ENV{TCMAKE_HOME}")
    else()
        get_filename_component(TCMAKE_HOME "${CMAKE_CURRENT_SOURCE_DIR}/../tcmake" ABSOLUTE)
    endif()
endif()
list(APPEND CMAKE_MODULE_PATH "${TCMAKE_HOME}/cmake")

include(tcmake)

# Declare dependency requirements (analogous to tcamake NEED_XXX flags).
tcmake_require(PTHREADS ZLIB)

# Declare targets using the tcmake helpers.
tcmake_add_executable(mybin
    SOURCES  src/mysrc.cpp
    INCLUDES include
    INSTALL)
```

Configure and build out-of-source:

```sh
cmake -S . -B build
cmake --build build -j
```

Or use the convenience wrapper:

```sh
tcmake/bin/tcmake_build.sh all       # configure + build
tcmake/bin/tcmake_build.sh test      # build + ctest
tcmake/bin/tcmake_build.sh install -p /usr/local
tcmake/bin/tcmake_build.sh distclean
```

## Files

The module hierarchy under `cmake/` includes the following files:

- **cmake/tcmake.cmake**
  The *entrypoint* module included by a project's `CMakeLists.txt`. It
  resolves `TCMAKE_HOME` / `TCMAKE_PROJECT`, sets sensible defaults, and pulls
  in the environment, dependency, and rules modules. Counterpart to
  tcamake's `tcamake_include`.

- **cmake/tcmake_env.cmake**
  Platform detection and platform-specific flags. Produces the
  `tcmake::platform` INTERFACE target carrying platform compile definitions,
  warning flags, and the default language standards. Counterpart to
  `tcamake_env`. Should not normally need modification other than to add new
  platform profiles.

- **cmake/tcmake_depends.cmake**
  Dependency definitions. This is the site-customizable file. Dependencies
  are requested via `tcmake_require(<FEATURE>...)` and resolved onto targets
  (find_package / pkg-config / system libs), with in-workspace sibling
  libraries registered via `tcmake_workspace_library()`. Counterpart to
  `tcamake_depends`.

- **cmake/tcmake_rules.cmake**
  Reusable build helper functions: `tcmake_add_executable`,
  `tcmake_add_library`, and `tcmake_add_docs`. These apply the platform
  interface and accumulated requirements automatically. Counterpart to
  `tcamake_autodepend`. Should not normally need modification.


## Public API

| Function | Purpose |
| --- | --- |
| `tcmake_require(<FEATURE>...)` | Register dependency features applied to all subsequent tcmake targets. |
| `tcmake_add_executable(<name> SOURCES ... [INCLUDES] [DEFINES] [OPTIONS] [LIBS] [REQUIRES] [INSTALL])` | Declare a program. |
| `tcmake_add_library(<name> SOURCES ... [TYPE STATIC\|SHARED\|BOTH] [PUBLIC_INCLUDES] [PRIVATE_INCLUDES] [DEFINES] [LIBS] [REQUIRES] [VERSION] [SOVERSION] [INSTALL] [EXPORT])` | Declare a library. |
| `tcmake_workspace_library(NAME <n> [LIB <l>] [SUBDIR <p>] ... [DEPENDS <feature>...])` | Register an in-workspace sibling source library as a requestable feature. `DEPENDS` features are linked after it. |
| `tcmake_add_docs([TARGET <t>] [DOXYFILE <f>] [ALL])` | Optional Doxygen documentation target. |
| `tcmake_apply_requirements(<target> [PUBLIC\|PRIVATE\|INTERFACE] [EXTRA ...])` | Apply accumulated requirements to an existing target. |


## Built-in dependency features

Requestable via `tcmake_require(...)`: `PTHREADS`, `LIBDL`, `LIBRT`,
`SOCKET`, `ZLIB`, `LZ4`, `OPENSSL`, `LIBCURL`, `LIBXML2`, `LIBPCAP`,
`NCURSES` / `LIBPANEL`, `MYSQL`, `LIBPQXX`, `NET_SNMP`, `RDKAFKA`, `TAGLIB`. <br>
Additional or site-specific dependencies are added by editing
`_tcmake_apply_feature` in `cmake/tcmake_depends.cmake` or by registering an
in-workspace library with `tcmake_workspace_library()`.

## Templates

Ready-to-copy scaffolding lives under `template/`:

- `template/CMakeLists.txt`   - top-level workspace aggregator
- `template/build.env`        - optional environment helper to source
- `template/project/`         - an executable sub-project
- `template/libproject/`      - a static+shared library sub-project with tests

## Helper scripts

- `bin/tcmake_build.sh` - a make-like cmake wrapper (config/build/test/install/clean).
- `bin/cfileinit.sh`    - generates C/C++ source/header files with include
  guards and optional namespace/class declarations.
