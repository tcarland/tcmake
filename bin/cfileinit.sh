#!/bin/bash
#
#     cfileinit.sh
#
#   A template generator for creating a C/C++ source and/or header file
#   with include guards, and optional namespace and class declarations.
#   Build-system agnostic; provided as a convenience within tcmake.
#
PNAME=${0##*/}
AUTHOR="tcarland@gmail.com"

SOURCENAME=
EXT=
DEFNAME=
NAMESPACE=
CLASS=1
HEADER_ONLY=

usage="
 Usage: $PNAME [-hCH] [-n namespace] <sourcefile>

   <sourcefile>            : The file to create, e.g. src/Foo.cpp or Foo.h
   --namespace | -n <name> : Wrap declarations in the given namespace
   --noclass   | -C        : Do not autogenerate a class declaration
   --header    | -H        : Create the header only (no source file)
   --help      | -h        : Show this help and exit

 A header (.h/.hpp) gets an include guard; a source (.c/.cc/.cpp) gets an
 include of its matching header when one is generated.
"

setSourceName()
{
    local filename=${1##*/}
    SOURCENAME=${filename%.*}
    EXT=${filename##*.}
}

setDefineName()
{
    local ns=$1
    local pre=""
    local Sr Er Nr
    Sr=${SOURCENAME^^}
    Er=${EXT^^}
    if [ -n "$ns" ]; then
        Nr=${ns^^}
        pre="_${Nr}"
    fi
    DEFNAME="${pre}_${Sr}_${Er}_"
}

isHeaderExt()
{
    case "$1" in
        h|hh|hpp|hxx|H) return 0 ;;
        *) return 1 ;;
    esac
}

createHeader()
{
    local filename=$1 srcname=$2 define=$3 ns=$4

    cat > "$filename" <<EOF
/**
  * @file ${filename##*/}
  * @author
  *
 **/
#ifndef $define
#define $define

EOF
    [ -n "$ns" ] && printf 'namespace %s {\n\n' "$ns" >> "$filename"

    if [ -n "$CLASS" ]; then
        cat >> "$filename" <<EOF
class ${srcname} {

  public:

    ${srcname}();
    ~${srcname}();
};

EOF
    fi

    [ -n "$ns" ] && printf '}  // namespace %s\n\n' "$ns" >> "$filename"

    printf '#endif  // %s\n' "$define" >> "$filename"
}

createSource()
{
    local filename=$1 srcname=$2 ns=$3 header=$4

    cat > "$filename" <<EOF
/**
  * @file ${filename##*/}
  * @author
  *
 **/
EOF
    [ -n "$header" ] && printf '#include "%s"\n' "$header" >> "$filename"
    printf '\n' >> "$filename"

    [ -n "$ns" ] && printf 'namespace %s {\n\n' "$ns" >> "$filename"

    if [ -n "$CLASS" ]; then
        cat >> "$filename" <<EOF
${srcname}::${srcname}()
{}

${srcname}::~${srcname}()
{}

EOF
    fi

    [ -n "$ns" ] && printf '}  // namespace %s\n' "$ns" >> "$filename"
}

# ----------------------
FILE=

while [ $# -gt 0 ]; do
    case "$1" in
        -h|--help)      echo "$usage"; exit 0 ;;
        -C|--noclass)   CLASS=; shift ;;
        -H|--header)    HEADER_ONLY=1; shift ;;
        -n|--namespace) NAMESPACE="$2"; shift 2 ;;
        *)              FILE="$1"; shift ;;
    esac
done

if [ -z "$FILE" ]; then
    echo "$usage"
    echo " Error: no source file given."
    exit 1
fi

if [ -e "$FILE" ]; then
    echo " Error: '$FILE' already exists; refusing to overwrite."
    exit 1
fi

dir=${FILE%/*}
[ "$dir" != "$FILE" ] && mkdir -p "$dir"

setSourceName "$FILE"
setDefineName "$NAMESPACE"

if isHeaderExt "$EXT"; then
    createHeader "$FILE" "$SOURCENAME" "$DEFNAME" "$NAMESPACE"
    echo " Created header '$FILE'"
else
    header=""
    if [ -z "$HEADER_ONLY" ]; then
        hdr="${dir:+$dir/}${SOURCENAME}.h"
        if [ ! -e "$hdr" ]; then
            EXT="h"
            setDefineName "$NAMESPACE"
            createHeader "$hdr" "$SOURCENAME" "$DEFNAME" "$NAMESPACE"
            echo " Created header '$hdr'"
        fi
        header="${SOURCENAME}.h"
    fi
    createSource "$FILE" "$SOURCENAME" "$NAMESPACE" "$header"
    echo " Created source '$FILE'"
fi

exit 0
