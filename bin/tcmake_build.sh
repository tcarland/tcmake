#!/bin/bash
#
#   tcmake_build.sh
#
#   A thin convenience wrapper around cmake for the tcmake workspace. It
#   provides make-like verbs (all, clean, distclean, install, test) on top
#   of an out-of-source cmake build directory, and resolves TCMAKE_HOME /
#   TCMAKE_PROJECT the same way the CMake modules do.
#
PNAME=${0##*/}
AUTHOR="Timothy C. Arland <tcarland at gmail dot com>"

SOURCE_DIR="$(realpath .)"
BUILD_DIR="${TCMAKE_BUILD_DIR:-build}"
BUILD_TYPE="${TCMAKE_BUILD_TYPE:-Release}"
JOBS="${TCMAKE_JOBS:-$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 4)}"
GENERATOR="${TCMAKE_GENERATOR:-}"
rt=0

# Resolve the tcmake environment (mirrors cmake/tcmake.cmake).
if [ -z "$TCMAKE_HOME" ]; then
    if [ -n "$TCMAKE_PROJECT" ]; then
        export TCMAKE_HOME="${TCMAKE_PROJECT}/tcmake"
    else
        # This script lives in <TCMAKE_HOME>/bin.
        export TCMAKE_HOME="$(realpath "$(dirname "$0")/..")"
    fi
fi
# TCMAKE_PROJECT is the workspace root (not the project being built); when
# unset, cmake/tcmake.cmake derives it from the source directory's parent.

usage="
 $PNAME - a cmake build wrapper for the tcmake environment.

 Synopsis:
   $PNAME [options] <command> [-- <extra cmake/ctest args>]

 Commands:
   config        : Configure the cmake build directory only.
   all | build   : Configure (if needed) and build all targets. (default)
   test          : Build then run ctest.
   install       : Build then install (honors TCMAKE_PREFIX).
   clean         : Remove built artifacts (cmake --build --target clean).
   distclean     : Remove the entire build directory.
   show          : Show the resolved environment and settings.

 Options:
   -b|--build-dir <dir>  : Build directory       (default: $BUILD_DIR)
   -t|--type <type>      : CMAKE_BUILD_TYPE       (default: $BUILD_TYPE)
   -j|--jobs <n>         : Parallel build jobs    (default: $JOBS)
   -G|--generator <gen>  : CMake generator        (default: cmake default)
   -p|--prefix <path>    : Install prefix (sets TCMAKE_PREFIX)
   -h|--help             : This help.
"

do_config()
{
    local args=("$@")
    local gen_args=()
    [ -n "$GENERATOR" ] && gen_args=(-G "$GENERATOR")

    cmake -S "$SOURCE_DIR" -B "$BUILD_DIR" \
        "${gen_args[@]}" \
        -DCMAKE_BUILD_TYPE="$BUILD_TYPE" \
        -DTCMAKE_HOME="$TCMAKE_HOME" \
        ${TCMAKE_PROJECT:+-DTCMAKE_PROJECT="$TCMAKE_PROJECT"} \
        ${TCMAKE_PREFIX:+-DCMAKE_INSTALL_PREFIX="$TCMAKE_PREFIX"} \
        "${args[@]}"
}

is_configured()
{
    [ -f "$BUILD_DIR/CMakeCache.txt" ] || return 1
    [ -f "$BUILD_DIR/Makefile" ] || [ -f "$BUILD_DIR/build.ninja" ]
}

do_build()
{
    # Also re-configure after a failed configure, which leaves a build
    # directory without a generated build system.
    is_configured || do_config || return $?
    cmake --build "$BUILD_DIR" -j "$JOBS" "$@"
}

do_show()
{
    echo ""
    echo "  TCMAKE_HOME     = $TCMAKE_HOME"
    echo "  TCMAKE_PROJECT  = ${TCMAKE_PROJECT:-<derived: parent of source>}"
    echo "  SOURCE_DIR      = $SOURCE_DIR"
    echo "  BUILD_DIR       = $BUILD_DIR"
    echo "  BUILD_TYPE      = $BUILD_TYPE"
    echo "  JOBS            = $JOBS"
    echo "  GENERATOR       = ${GENERATOR:-<cmake default>}"
    echo "  TCMAKE_PREFIX   = ${TCMAKE_PREFIX:-<unset>}"
    echo ""
}

# ----------------------
action=""
passthru=()

while [ $# -gt 0 ]; do
    case "$1" in
        -h|--help)      echo "$usage"; exit 0 ;;
        -b|--build-dir) BUILD_DIR="$2"; shift 2 ;;
        -t|--type)      BUILD_TYPE="$2"; shift 2 ;;
        -j|--jobs)      JOBS="$2"; shift 2 ;;
        -G|--generator) GENERATOR="$2"; shift 2 ;;
        -p|--prefix)    export TCMAKE_PREFIX="$2"; shift 2 ;;
        --)             shift; passthru=("$@"); break ;;
        *)              action="$1"; shift ;;
    esac
done

[ -z "$action" ] && action="all"

case "$action" in
    config)
        do_config "${passthru[@]}"; rt=$?
        ;;
    all|build)
        do_build "${passthru[@]}"; rt=$?
        ;;
    test)
        do_build && ( cd "$BUILD_DIR" && ctest --output-on-failure "${passthru[@]}" ); rt=$?
        ;;
    install)
        do_build && cmake --install "$BUILD_DIR" "${passthru[@]}"; rt=$?
        ;;
    clean)
        [ -d "$BUILD_DIR" ] && cmake --build "$BUILD_DIR" --target clean; rt=$?
        ;;
    distclean)
        rm -rf "$BUILD_DIR"; rt=$?
        echo "  removed '$BUILD_DIR'"
        ;;
    show)
        do_show
        ;;
    *)
        echo "$usage"
        echo " Unknown command: '$action'"
        rt=1
        ;;
esac

exit $rt
