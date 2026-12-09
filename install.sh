#!/usr/bin/env bash
#
# Install mmath.
#
#   ./install.sh                     install under ~/.local
#   PREFIX=/usr/local ./install.sh   install under /usr/local
#   ./install.sh --no-kernel         don't run the kernel to make word lists
#   ./install.sh --uninstall         remove what install.sh installed
#
# Installs:
#   $PREFIX/bin/mmath
#   $PREFIX/share/mmath/   data: word lists, readline settings, the rlwrap
#                          filter, and the kernel hook for session names
#
# The word lists (Mathematica's names) are generated with your own kernel,
# found as mmath finds it ($MMATH_KERNEL, else math or wolfram on PATH).
# If that fails, the copies in share/ are installed instead.

set -e

here=$(cd "$(dirname "$0")" && pwd)
PREFIX=${PREFIX:-$HOME/.local}
bindir=$PREFIX/bin
datadir=$PREFIX/share/mmath
data_files="symbols.txt named_chars.txt mmath.inputrc session.wl"
filter=filters/mmath_filter
obsolete_files="mma_words"
use_kernel=1

case ${1:-} in
    '') ;;
    --no-kernel) use_kernel=0 ;;
    --uninstall)
        rm -f "$bindir/mmath"
        for f in $data_files $filter $obsolete_files; do
            rm -f "$datadir/$f"
        done
        rmdir "$datadir/filters" "$datadir" 2>/dev/null || true
        echo "Removed $bindir/mmath and $datadir"
        exit 0
        ;;
    -h|--help)
        sed -n '3,18s/^# \{0,1\}//p' "$0"
        exit 0
        ;;
    *)
        echo "install.sh: unknown argument '$1' (try --help)" >&2
        exit 1
        ;;
esac

install -d "$bindir" "$datadir" "$datadir/filters"
install -m 755 "$here/mmath" "$bindir/mmath"
for f in $data_files; do
    install -m 644 "$here/share/$f" "$datadir/$f"
done
install -m 755 "$here/share/$filter" "$datadir/$filter"
for f in $obsolete_files; do
    rm -f "$datadir/$f"
done
echo "Installed $bindir/mmath"
echo "Installed data in $datadir"

# Generate the word lists with the user's kernel.
if [ "$use_kernel" = 1 ]; then
    kernel=${MMATH_KERNEL:-}
    [ -n "$kernel" ] || kernel=$(type -P math || type -P wolfram || true)
    if [ -z "$kernel" ]; then
        echo "Note: no Mathematica kernel found; installed the bundled word lists."
    else
        echo "Generating word lists with $kernel ..."
        tmp=$(mktemp -d "${TMPDIR:-/tmp}/mmath-install.XXXXXX")
        if "$kernel" -script "$here/tools/make-wordlists.wls" "$tmp" &&
           [ -s "$tmp/symbols.txt" ] && [ -s "$tmp/named_chars.txt" ]; then
            install -m 644 "$tmp/symbols.txt" "$tmp/named_chars.txt" "$datadir/"
        else
            echo "Note: that failed; installed the bundled word lists."
        fi
        rm -rf "$tmp"
    fi
fi

# Is the new mmath the one the shell will run?
found=$(type -P mmath || true)
if [ -z "$found" ]; then
    echo "Note: $bindir is not on your PATH. Add it, or run $bindir/mmath."
elif [ "$found" -ef "$bindir/mmath" ]; then
    :
else
    echo "Note: another mmath comes first on your PATH: $found"
    echo "      Remove it, or put $bindir earlier in PATH."
fi

for tool in rlwrap python3 fzf; do
    if ! type -P "$tool" >/dev/null; then
        case $tool in
            rlwrap) echo "Note: mmath needs rlwrap; install it with your package manager." ;;
            python3) echo "Note: without python3, completion is basic and there is no fzf search." ;;
            fzf) echo "Note: install fzf for fuzzy history search with Ctrl-R." ;;
        esac
    fi
done
