#!/usr/bin/env bash
#
# Install mmath.
#
#   ./install.sh                     install under ~/.local
#   PREFIX=/usr/local ./install.sh   install under /usr/local
#   ./install.sh --uninstall         remove what install.sh installed
#
# Installs:
#   $PREFIX/bin/mmath
#   $PREFIX/share/mmath/   data files (the completion word list)
#
# mmath finds its data in ../share/mmath relative to itself, so any PREFIX
# works without further setup.

set -e

here=$(cd "$(dirname "$0")" && pwd)
PREFIX=${PREFIX:-$HOME/.local}
bindir=$PREFIX/bin
datadir=$PREFIX/share/mmath
data_files="mma_words"

case ${1:-} in
    '') ;;
    --uninstall)
        rm -f "$bindir/mmath"
        for f in $data_files; do
            rm -f "$datadir/$f"
        done
        rmdir "$datadir" 2>/dev/null || true
        echo "Removed $bindir/mmath and $datadir"
        exit 0
        ;;
    -h|--help)
        sed -n '3,14s/^# \{0,1\}//p' "$0"
        exit 0
        ;;
    *)
        echo "install.sh: unknown argument '$1' (try --help)" >&2
        exit 1
        ;;
esac

install -d "$bindir" "$datadir"
install -m 755 "$here/mmath" "$bindir/mmath"
for f in $data_files; do
    install -m 644 "$here/$f" "$datadir/$f"
done
echo "Installed $bindir/mmath"
echo "Installed data in $datadir"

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
