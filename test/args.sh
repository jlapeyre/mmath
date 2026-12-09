#!/usr/bin/env bash
#
# Tests for mmath's command-line handling. They run `mmath --dry-run` with a
# fake kernel, so neither Mathematica nor rlwrap is needed.
#
# Usage: test/args.sh            (or: MMATH=/path/to/mmath test/args.sh)

# Literal $ in Mathematica code is intended:
# shellcheck disable=SC2016

here=$(cd "$(dirname "$0")" && pwd)
MMATH=${MMATH:-$here/../mmath}

tmp=$(mktemp -d "${TMPDIR:-/tmp}/mmath-test.XXXXXX") || exit 1
trap 'rm -rf "$tmp"' EXIT

fake=$tmp/fakebin/math
mkdir -p "$tmp/fakebin" "$tmp/home"
printf '#!/bin/sh\nexit 0\n' > "$fake"
chmod +x "$fake"

# Run with a clean environment, so the user's settings don't leak in.
unset MMATH_KERNEL MMATH_DATA_DIR XDG_DATA_HOME
export HOME=$tmp/home

npass=0
nfail=0

pass() { npass=$((npass + 1)); }

fail() {
    nfail=$((nfail + 1))
    printf 'FAIL: %s\n' "$1"
    shift
    [ $# -gt 0 ] && printf '      %s\n' "$@"
}

# run ARGS...: run `mmath --dry-run ARGS...`. Sets OUT (stdout), ERR
# (stderr), STATUS, and the array GOT (the command, unquoted).
run() {
    OUT=$("$MMATH" --dry-run "$@" 2>"$tmp/stderr")
    STATUS=$?
    ERR=$(cat "$tmp/stderr")
    GOT=()
    [ "$STATUS" = 0 ] && eval "GOT=($OUT)"
}

# kernel_args: set KARGS to the arguments after the kernel path in GOT.
kernel_args() {
    local i found=0
    KARGS=()
    for ((i = 0; i < ${#GOT[@]}; i++)); do
        if [ "$found" = 1 ]; then
            KARGS+=("${GOT[$i]}")
        elif [ "${GOT[$i]}" = "$fake" ]; then
            found=1
        fi
    done
}

# rlwrap_args: set RARGS to the arguments between rlwrap and the kernel.
rlwrap_args() {
    local i
    RARGS=()
    for ((i = 1; i < ${#GOT[@]}; i++)); do
        [ "${GOT[$i]}" = "$fake" ] && break
        RARGS+=("${GOT[$i]}")
    done
}

# expect_kernel NAME EXPECTED... -- ARGS...: check the kernel's argv.
expect_kernel() {
    local name=$1 want=() a
    shift
    while [ $# -gt 0 ] && [ "$1" != -- ]; do
        want+=("$1")
        shift
    done
    shift
    run --kernel "$fake" "$@"
    if [ "$STATUS" != 0 ]; then
        fail "$name" "exit status $STATUS" "$ERR"
        return
    fi
    kernel_args
    if [ "${#KARGS[@]}" != "${#want[@]}" ]; then
        fail "$name" "want: ${want[*]}" "got:  ${KARGS[*]}"
        return
    fi
    for ((a = 0; a < ${#want[@]}; a++)); do
        if [ "${KARGS[$a]}" != "${want[$a]}" ]; then
            fail "$name" "arg $a: want [${want[$a]}]" "       got  [${KARGS[$a]}]"
            return
        fi
    done
    pass
}

# has_rlwrap_arg ARG: is ARG among RARGS?
has_rlwrap_arg() {
    local a
    for a in "${RARGS[@]}"; do
        [ "$a" = "$1" ] && return 0
    done
    return 1
}

# rlwrap_value OPT: print the value after OPT in RARGS.
rlwrap_value() {
    local i
    for ((i = 0; i < ${#RARGS[@]}; i++)); do
        if [ "${RARGS[$i]}" = "$1" ]; then
            printf '%s\n' "${RARGS[$((i + 1))]}"
            return
        fi
    done
}

contains() {  # contains STRING PART
    case $1 in *"$2"*) return 0 ;; esac
    return 1
}

check() {  # check NAME CONDITION...: pass if the command succeeds
    local name=$1
    shift
    if "$@"; then pass; else fail "$name" "$*"; fi
}

# --- Kernel arguments reach the kernel unchanged ---------------------------

expect_kernel "plain run" \
    -run 'Print["Hello"]' -rawterm -- -run 'Print["Hello"]'
expect_kernel "comma and space in -run" \
    -run 'Print["a, b"]' -rawterm -- -run 'Print["a, b"]'
expect_kernel "dollar sign" \
    -run 'x = $Version' -rawterm -- -run 'x = $Version'
expect_kernel "backtick (context mark)" \
    -run 'a`b = 1' -rawterm -- -run 'a`b = 1'
expect_kernel "single quote (derivative)" \
    -run "f'[x]" -rawterm -- -run "f'[x]"
expect_kernel "backslash" \
    -run 'Print["\[Alpha]\n"]' -rawterm -- -run 'Print["\[Alpha]\n"]'
expect_kernel "glob characters" \
    -run 'Names["*"]' -rawterm -- -run 'Names["*"]'
expect_kernel "option=value form" \
    -initfile foo.m -rawterm -- -initfile=foo.m
expect_kernel "file name with spaces" \
    -initfile 'my file.m' -rawterm -- -initfile 'my file.m'
expect_kernel "several options" \
    -noinit -run 1 -noprompt -rawterm -- -noinit -run 1 -noprompt
expect_kernel "-rawterm given once" \
    -noinit -rawterm -- -rawterm -noinit
expect_kernel "unknown option dropped" \
    -noinit -rawterm -- -bogus -noinit
check "unknown option warns" contains "$ERR" -bogus

run --kernel "$fake" -run
check "-run without a value fails" [ "$STATUS" != 0 ]

# --- mmath's own options ----------------------------------------------------

run --kernel "$fake"
rlwrap_args
check "runs rlwrap" [ "${GOT[0]}" = rlwrap ]
check "readline name is mmath" [ "$(rlwrap_value -C)" = mmath ]
check "history file" [ "$(rlwrap_value -H)" = "$HOME/.mmath_history" ]
check "default prompt color" has_rlwrap_arg -pCyan
check "file completion on" has_rlwrap_arg -c
check "remember on" has_rlwrap_arg -r

run --kernel "$fake" -p yellow
rlwrap_args
check "-p COLOR" has_rlwrap_arg -pyellow

run --kernel "$fake" --prompt-color '1;31'
rlwrap_args
check "--prompt-color COLOR" has_rlwrap_arg '-p1;31'

run --kernel "$fake" --prompt-color=green
rlwrap_args
check "--prompt-color=COLOR" has_rlwrap_arg -pgreen

run --kernel "$fake" --no-c --no-r --no-z --no-f
rlwrap_args
check "--no-c" eval '! has_rlwrap_arg -c'
check "--no-r" eval '! has_rlwrap_arg -r'
check "--no-z" eval '! has_rlwrap_arg -z'
check "--no-f" eval '! has_rlwrap_arg -f'

# --- Finding the kernel -----------------------------------------------------

PATH=$tmp/fakebin:$PATH run
check "math is found on PATH" [ "${GOT[${#GOT[@]} - 2]}" = "$fake" ]
mkdir -p "$tmp/empty"
bash=$(type -P bash)
OUT=$(PATH=$tmp/empty "$bash" "$MMATH" --dry-run 2>&1)
check "no kernel on PATH fails" [ $? != 0 ]
check "no kernel on PATH: error names MMATH_KERNEL" contains "$OUT" MMATH_KERNEL
MMATH_KERNEL=$fake run
check "MMATH_KERNEL is used" [ "${GOT[${#GOT[@]} - 2]}" = "$fake" ]
MMATH_KERNEL=/nonexistent run --kernel "$fake"
check "--kernel overrides MMATH_KERNEL" [ "$STATUS" = 0 ]
run --kernel /nonexistent
check "missing kernel fails" [ "$STATUS" != 0 ]
PATH=$tmp/fakebin:$PATH run --kernel math
check "--kernel NAME is looked up on PATH" [ "${GOT[${#GOT[@]} - 2]}" = "$fake" ]

# --- Finding the word list --------------------------------------------------

# An installed layout: PREFIX/bin/mmath and PREFIX/share/mmath/mma_words.
prefix=$tmp/prefix
mkdir -p "$prefix/bin"
cp "$MMATH" "$prefix/bin/mmath"

OUT=$("$prefix/bin/mmath" --dry-run --kernel "$fake" 2>"$tmp/stderr")
ERR=$(cat "$tmp/stderr")
check "no word list: warns" contains "$ERR" mma_words
eval "GOT=($OUT)"
rlwrap_args
check "no word list: no -f" eval '! has_rlwrap_arg -f'

mkdir -p "$prefix/share/mmath"
: > "$prefix/share/mmath/mma_words"
MMATH=$prefix/bin/mmath run --kernel "$fake"
rlwrap_args
check "word list in PREFIX/share/mmath" \
    [ "$(rlwrap_value -f)" = "$prefix/share/mmath/mma_words" ]

mkdir -p "$tmp/data"
: > "$tmp/data/mma_words"
MMATH_DATA_DIR=$tmp/data MMATH=$prefix/bin/mmath run --kernel "$fake"
rlwrap_args
check "MMATH_DATA_DIR comes first" [ "$(rlwrap_value -f)" = "$tmp/data/mma_words" ]

ln -s "$prefix/bin/mmath" "$tmp/fakebin/mmath-link"
MMATH=$tmp/fakebin/mmath-link run --kernel "$fake"
rlwrap_args
check "symlinked script finds its data" \
    [ "$(rlwrap_value -f)" = "$prefix/share/mmath/mma_words" ]

# --- Help and version ---------------------------------------------------------

OUT=$("$MMATH" --help 2>&1)
check "--help exits 0" [ $? = 0 ]
check "--help is not shell-expanded" contains "$OUT" '$LicenseID'
OUT=$("$MMATH" --version)
check "--version" contains "$OUT" "mmath 0."

# --- Dry run has no side effects ------------------------------------------------

printf 'old\n' > "$HOME/.math_history"
run --kernel "$fake"
check "--dry-run doesn't copy history" [ ! -e "$HOME/.mmath_history" ]

printf '%d passed, %d failed\n' "$npass" "$nfail"
[ "$nfail" = 0 ]
