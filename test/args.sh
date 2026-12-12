#!/usr/bin/env bash
#
# Tests for mmath's command-line handling. They run `mmath --dry-run` with a
# fake kernel, rlwrap, python3 and fzf on a PATH of their own, so the results
# don't depend on what is installed. Neither Mathematica nor rlwrap is needed.
#
# Usage: test/args.sh            (or: MMATH=/path/to/mmath test/args.sh)

# Literal $ in Mathematica code is intended:
# shellcheck disable=SC2016

here=$(cd "$(dirname "$0")" && pwd)
MMATH=${MMATH:-$here/../mmath}
REPO_SHARE=$(cd "$here/../share" && pwd -P)
BASH_BIN=$(type -P bash)

tmp=$(mktemp -d "${TMPDIR:-/tmp}/mmath-test.XXXXXX") || exit 1
trap 'rm -rf "$tmp"' EXIT
tmp=$(cd -P "$tmp" && pwd)

# Fake programs. bin/ has everything; the others lack one program each.
mkfake() {  # mkfake DIR NAME...
    local d=$1 n
    shift
    mkdir -p "$d"
    for n in "$@"; do
        printf '#!/bin/sh\nexit 0\n' > "$d/$n"
        chmod +x "$d/$n"
    done
    ln -sf "$(type -P readlink)" "$d/readlink"
}
mkfake "$tmp/bin" math rlwrap python3 fzf
mkfake "$tmp/nofzf" math rlwrap python3
mkfake "$tmp/nopython" math rlwrap fzf
mkfake "$tmp/nokernel" rlwrap python3 fzf
mkfake "$tmp/wolframonly" wolfram rlwrap python3 fzf
# setpriv: one that knows --pdeathsig (util-linux 2.33+) and an older one.
mkdir -p "$tmp/setpriv" "$tmp/oldsetpriv"
cp "$tmp/bin/"* "$tmp/setpriv/"
cp "$tmp/bin/"* "$tmp/oldsetpriv/"
printf '#!/bin/sh\necho " --pdeathsig keep|clear|<signal>"\n' > "$tmp/setpriv/setpriv"
printf '#!/bin/sh\necho " --reuid <id>"\n' > "$tmp/oldsetpriv/setpriv"
chmod +x "$tmp/setpriv/setpriv" "$tmp/oldsetpriv/setpriv"
fake=$tmp/bin/math
# rlwrap's Python module, where mmath looks for it relative to rlwrap.
mkdir -p "$tmp/share/rlwrap/filters"
: > "$tmp/share/rlwrap/filters/rlwrapfilter.py"
mkdir -p "$tmp/home" "$tmp/run"

# A clean environment, so the user's settings don't leak in.
unset MMATH_KERNEL MMATH_DATA_DIR XDG_DATA_HOME INPUTRC
export HOME=$tmp/home
export XDG_RUNTIME_DIR=$tmp/run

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
# (stderr), STATUS, and the array GOT (the command, unquoted). Set MMATH to
# run another copy of the script, and MPATH to give it another PATH (the
# default has all the fake programs).
run() {
    OUT=$(PATH=${MPATH:-$tmp/bin} "$BASH_BIN" "$MMATH" --dry-run "$@" 2>"$tmp/stderr")
    STATUS=$?
    ERR=$(cat "$tmp/stderr")
    GOT=()
    [ "$STATUS" = 0 ] && eval "GOT=($OUT)"
    split_command
}

# split_command: split GOT into ENVS (VAR=value words after `env`), RARGS
# (between rlwrap and the kernel) and KARGS (after the kernel). WRAPS is
# "rlwrap kernel" with each of them that is run by `setpriv --pdeathsig HUP
# --` (the words are checked); KERNEL_SEEN is the kernel.
split_command() {
    local i=0 n=${#GOT[@]}
    ENVS=()
    RARGS=()
    KARGS=()
    WRAPS=
    if [ "${GOT[0]}" = env ]; then
        i=1
        while [ $i -lt "$n" ] && [ "${GOT[$i]}" != rlwrap ] &&
              [ "${GOT[$i]}" != "$tmp/setpriv/setpriv" ]; do
            ENVS+=("${GOT[$i]}")
            i=$((i + 1))
        done
    fi
    if [ "${GOT[$i]}" = "$tmp/setpriv/setpriv" ]; then
        [ "${GOT[*]:$i:4}" = "${GOT[$i]} --pdeathsig HUP --" ] && WRAPS="rlwrap"
        i=$((i + 4))
    fi
    if [ "${GOT[$i]}" = rlwrap ]; then
        i=$((i + 1))
        while [ $i -lt "$n" ]; do
            case ${GOT[$i]} in
                */math|*/wolfram) break ;;
                "$tmp/setpriv/setpriv")
                    [ "${GOT[*]:$i:4}" = "${GOT[$i]} --pdeathsig HUP --" ] &&
                        WRAPS="$WRAPS kernel"
                    i=$((i + 4))
                    break
                    ;;
            esac
            RARGS+=("${GOT[$i]}")
            i=$((i + 1))
        done
    fi
    WRAPS=${WRAPS# }
    KERNEL_SEEN=${GOT[$i]}
    i=$((i + 1))
    while [ $i -lt "$n" ]; do
        KARGS+=("${GOT[$i]}")
        i=$((i + 1))
    done
}

has() {  # has WORD ELEMENTS...: is WORD among the elements?
    local w=$1 a
    shift
    for a in "$@"; do
        [ "$a" = "$w" ] && return 0
    done
    return 1
}

has_rl() { has "$1" "${RARGS[@]}"; }
has_k() { has "$1" "${KARGS[@]}"; }

# rl_value OPT: print the value after OPT in RARGS.
rl_value() {
    local i
    for ((i = 0; i < ${#RARGS[@]}; i++)); do
        if [ "${RARGS[$i]}" = "$1" ]; then
            printf '%s\n' "${RARGS[$((i + 1))]}"
            return
        fi
    done
}

# env_value VAR: print VAR's value in ENVS; fail if it isn't set there.
env_value() {
    local e
    for e in "${ENVS[@]}"; do
        case $e in
            "$1="*) printf '%s\n' "${e#*=}"; return 0 ;;
        esac
    done
    return 1
}

contains() {  # contains STRING PART
    case $1 in *"$2"*) return 0 ;; esac
    return 1
}

check() {  # check NAME COMMAND...: pass if the command succeeds
    local name=$1
    shift
    if "$@" >/dev/null; then pass; else fail "$name" "$*"; fi
}

check_not() {  # check_not NAME COMMAND...: pass if the command fails
    local name=$1
    shift
    if "$@" >/dev/null; then fail "$name" "not: $*"; else pass; fi
}

# expect_kernel NAME EXPECTED... -- ARGS...: check the kernel's argv. Runs
# with --no-session-completion, so the hook's -run doesn't come first.
expect_kernel() {
    local name=$1 want=() a
    shift
    while [ $# -gt 0 ] && [ "$1" != -- ]; do
        want+=("$1")
        shift
    done
    shift
    run --no-session-completion "$@"
    if [ "$STATUS" != 0 ]; then
        fail "$name" "exit status $STATUS" "$ERR"
        return
    fi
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
expect_kernel "unknown option passed through" \
    -bogus -noinit -rawterm -- -bogus -noinit
check "unknown option: note" contains "$ERR" "passing -bogus"
expect_kernel "everything after -- passed unchanged" \
    -initfile=x.m --no-fzf -rawterm -- -- -initfile=x.m --no-fzf
expect_kernel "known options: no note" -noinit -rawterm -- -noinit
check "known options: no note" [ -z "$ERR" ]

run -run
check "-run without a value fails" [ "$STATUS" != 0 ]
run --bogus
check "unknown --option fails" [ "$STATUS" != 0 ]
check "unknown --option: message" contains "$ERR" "--bogus"

# --- Batch and info options run the kernel directly --------------------------

run -script foo.wl
check "-script: kernel runs directly" [ "${GOT[0]}" = "$fake" ]
check "-script: arguments" [ "${GOT[*]}" = "$fake -script foo.wl" ]
run -version
check "-version: no rlwrap, no -rawterm" [ "${GOT[*]}" = "$fake -version" ]
run -licenseinfo
check "-licenseinfo runs directly" [ "${GOT[*]}" = "$fake -licenseinfo" ]

# --- The rlwrap command ----------------------------------------------------

run
check "runs rlwrap under env" [ "${GOT[0]}" = env ]
check "kernel found on PATH" [ "$KERNEL_SEEN" = "$fake" ]
check "readline name is mmath" [ "$(rl_value -C)" = mmath ]
check "history file" [ "$(rl_value -H)" = "$HOME/.mmath_history" ]
check_not "stdout not a terminal: no color" has_rl -pCyan
check "stdout not a terminal: filter told no color" [ "$(env_value MMATH_COLOR)" = 0 ]
check_not "no -c" has_rl -c
check_not "no -r" has_rl -r
check "filter" [ "$(rl_value -z)" = mmath_filter ]
check "word list" [ "$(rl_value -f)" = "$REPO_SHARE/symbols.txt" ]
check "filter dir" [ "$(env_value RLWRAP_FILTERDIR)" = "$REPO_SHARE/filters" ]
check "rlwrap's python dir" \
    [ "$(env_value MMATH_RLWRAP_FILTERDIR)" = "$tmp/share/rlwrap/filters" ]
check "data dir" [ "$(env_value MMATH_DATA_DIR)" = "$REPO_SHARE" ]
check "completes everything" \
    [ "$(env_value MMATH_COMPLETE)" = symbols,files,session ]
check "fzf" [ "$(env_value MMATH_FZF)" = "$tmp/bin/fzf" ]
check "inputrc in the session dir" \
    [ "$(env_value INPUTRC)" = "$tmp/run/mmath.XXXXXX/inputrc" ]
check "session dir" [ "$(env_value MMATH_SESSION_DIR)" = "$tmp/run/mmath.XXXXXX" ]
check "session hook first" [ "${KARGS[0]}" = -run ]
check "session hook loads session.wl" \
    contains "${KARGS[1]}" "Get[\"$REPO_SHARE/session.wl\"]"
check "-rawterm last" [ "${KARGS[${#KARGS[@]} - 1]}" = -rawterm ]

run -run 'Print[1]'
check "hook, then the user's -run" \
    [ "${KARGS[2]} ${KARGS[3]}" = "-run Print[1]" ]

run -p yellow
check "-p COLOR" has_rl -pyellow
run --prompt-color '1;31'
check "--prompt-color COLOR" has_rl '-p1;31'
run --prompt-color=green
check "--prompt-color=COLOR" has_rl -pgreen
run --prompt-colour blue
check "--prompt-colour" has_rl -pblue
run --color=always -p yellow
check "-p with color on" has_rl -pyellow

# --- Color --------------------------------------------------------------------

run --color=always
check "--color=always: prompt color" has_rl -pCyan
check "--color=always: filter colors" [ "$(env_value MMATH_COLOR)" = 1 ]
check "prompt color for the filter" [ "$(env_value MMATH_PROMPT_COLOR)" = Cyan ]
run --color
check "--color means always" [ "$(env_value MMATH_COLOR)" = 1 ]
run --colour=always
check "--colour" [ "$(env_value MMATH_COLOR)" = 1 ]
run --color=never
check "--color=never" [ "$(env_value MMATH_COLOR)" = 0 ]
check_not "--color=never: plain prompt" has_rl -pCyan
run --color=never -p red
check "--color=never -p red: prompt colored as asked" has_rl -pred
check "--color=never -p red: no other color" [ "$(env_value MMATH_COLOR)" = 0 ]
NO_COLOR=1 run --color=auto
check "NO_COLOR" [ "$(env_value MMATH_COLOR)" = 0 ]
NO_COLOR=1 run --color=always
check "--color=always beats NO_COLOR" [ "$(env_value MMATH_COLOR)" = 1 ]
run --color=sometimes
check "--color=bad fails" [ "$STATUS" != 0 ]
run --color=always -p yellow
check "-p sets the filter's prompt color" \
    [ "$(env_value MMATH_PROMPT_COLOR)" = yellow ]

run --history-file /x/hist
check "--history-file" [ "$(rl_value -H)" = /x/hist ]
run --rlwrap-opts '-m -M .wl'
check "--rlwrap-opts" [ "$(rl_value -M)" = .wl ]
check "--rlwrap-opts -m" has_rl -m

# --- Feature flags ----------------------------------------------------------

run --no-fzf
check "--no-fzf" [ "$(env_value MMATH_FZF)" = "" ]
run --no-z
check "--no-z (old name)" [ "$(env_value MMATH_FZF)" = "" ]
MPATH=$tmp/nofzf run
check "fzf not installed" [ "$(env_value MMATH_FZF)" = "" ]
check "fzf not installed: filter still used" [ "$(rl_value -z)" = mmath_filter ]

run --no-symbol-completion
check "--no-symbol-completion" [ "$(env_value MMATH_COMPLETE)" = files,session ]
check "--no-symbol-completion keeps -f" [ -n "$(rl_value -f)" ]
run --no-f
check "--no-f (old name)" [ "$(env_value MMATH_COMPLETE)" = files,session ]
run --no-file-completion
check "--no-file-completion" [ "$(env_value MMATH_COMPLETE)" = symbols,session ]
run --no-c
check "--no-c (old name)" [ "$(env_value MMATH_COMPLETE)" = symbols,session ]
run --no-session-completion
check "--no-session-completion" [ "$(env_value MMATH_COMPLETE)" = symbols,files ]
check_not "--no-session-completion: no hook" has_k -run
check_not "--no-session-completion: no session file" env_value MMATH_SESSION_DIR
run --no-symbol-completion --no-file-completion --no-session-completion
check_not "nothing to complete: no -f" has_rl -f
run --no-r
check "--no-r accepted" [ "$STATUS" = 0 ]

MPATH=$tmp/nopython run
check "no python3: warns" contains "$ERR" python3
check_not "no python3: no filter" has_rl -z
check "no python3: word list still used" \
    [ "$(rl_value -f)" = "$REPO_SHARE/symbols.txt" ]
check_not "no python3: no session hook" has_k -run
check "no python3: inputrc still used" env_value INPUTRC

# --- setpriv: no kernel left running if mmath is killed ---------------------

run
check "no setpriv: not used" [ -z "$WRAPS" ]
MPATH=$tmp/setpriv run
check "setpriv --pdeathsig: rlwrap and kernel" [ "$WRAPS" = "rlwrap kernel" ]
check "setpriv --pdeathsig: kernel found" [ "$KERNEL_SEEN" = "$tmp/setpriv/math" ]
check "setpriv --pdeathsig: rlwrap options" [ "$(rl_value -z)" = mmath_filter ]
check "setpriv --pdeathsig: env" [ "$(env_value MMATH_COLOR)" = 0 ]
MPATH=$tmp/oldsetpriv run
check_not "setpriv without --pdeathsig: not used" \
    has "$tmp/oldsetpriv/setpriv" "${GOT[@]}"
MPATH=$tmp/setpriv run -script x.wl
check "setpriv: not for batch options" [ "${GOT[*]}" = "$tmp/setpriv/math -script x.wl" ]

# --- Finding the kernel -----------------------------------------------------

MMATH_KERNEL=$tmp/nofzf/math run
check "MMATH_KERNEL is used" [ "$KERNEL_SEEN" = "$tmp/nofzf/math" ]
MMATH_KERNEL=/nonexistent run --kernel "$fake"
check "--kernel overrides MMATH_KERNEL" [ "$STATUS" = 0 ]
run --kernel /nonexistent
check "missing kernel fails" [ "$STATUS" != 0 ]
run --kernel math
check "--kernel NAME is looked up on PATH" [ "$KERNEL_SEEN" = "$fake" ]
MPATH=$tmp/wolframonly run
check "wolfram if there's no math" [ "$KERNEL_SEEN" = "$tmp/wolframonly/wolfram" ]
MPATH=$tmp/nokernel run
check "no kernel on PATH fails" [ "$STATUS" != 0 ]
check "no kernel on PATH: error names MMATH_KERNEL" contains "$ERR" MMATH_KERNEL

# --- Finding the data directory ---------------------------------------------

# An installed layout: PREFIX/bin/mmath and PREFIX/share/mmath/.
prefix=$tmp/prefix
mkdir -p "$prefix/bin"
cp "$MMATH" "$prefix/bin/mmath"

MMATH=$prefix/bin/mmath run
check "no data dir: warns" contains "$ERR" "data directory"
check_not "no data dir: no -f" has_rl -f
check_not "no data dir: no filter" has_rl -z

mkdir -p "$HOME/.Wolfram"
: > "$HOME/.Wolfram/mma_words"
MMATH=$prefix/bin/mmath run
check "old word list as fallback" [ "$(rl_value -f)" = "$HOME/.Wolfram/mma_words" ]
rm "$HOME/.Wolfram/mma_words"

mkdir -p "$prefix/share/mmath/filters"
cp "$REPO_SHARE"/*.txt "$REPO_SHARE"/*.wl "$REPO_SHARE"/*.inputrc "$prefix/share/mmath/"
cp "$REPO_SHARE/filters/mmath_filter" "$prefix/share/mmath/filters/"
MMATH=$prefix/bin/mmath run
check "data in PREFIX/share/mmath" \
    [ "$(env_value MMATH_DATA_DIR)" = "$prefix/share/mmath" ]
check "installed: filter used" [ "$(rl_value -z)" = mmath_filter ]

mkdir -p "$tmp/data"
: > "$tmp/data/symbols.txt"
MMATH_DATA_DIR=$tmp/data MMATH=$prefix/bin/mmath run
check "MMATH_DATA_DIR comes first" [ "$(rl_value -f)" = "$tmp/data/symbols.txt" ]
check_not "data dir without the filter: no filter" has_rl -z

ln -s "$prefix/bin/mmath" "$tmp/mmath-link"
MMATH=$tmp/mmath-link run
check "symlinked script finds its data" \
    [ "$(env_value MMATH_DATA_DIR)" = "$prefix/share/mmath" ]

# --- Help and version ---------------------------------------------------------

OUT=$("$BASH_BIN" "$MMATH" --help 2>&1)
check "--help exits 0" [ $? = 0 ]
check "--help is not shell-expanded" contains "$OUT" '$MMATH_KERNEL'
OUT=$("$BASH_BIN" "$MMATH" --version)
check "--version" contains "$OUT" "mmath 0."

# --- Dry run has no side effects ------------------------------------------------

printf 'old\n' > "$HOME/.math_history"
run
check "--dry-run doesn't copy history" [ ! -e "$HOME/.mmath_history" ]
check "--dry-run doesn't make a session dir" [ -z "$(ls "$tmp/run")" ]

printf '%d passed, %d failed\n' "$npass" "$nfail"
[ "$nfail" = 0 ]
