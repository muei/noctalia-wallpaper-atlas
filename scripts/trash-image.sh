#!/bin/sh
# Only move a regular image directly inside the chosen save directory to trash.
# Never follow file symlinks or fall back to permanent deletion.
set -eu
directory=$1
image=$2
shift 2
[ ! -L "$image" ] && [ -f "$image" ] || exit 1
directory=$(realpath -e -- "$directory")
image=$(realpath -e -- "$image")
[ "$(dirname -- "$image")" = "$directory" ] || exit 1
case "$image" in
  *.[jJ][pP][gG]|*.[jJ][pP][eE][gG]|*.[pP][nN][gG]|*.[wW][eE][bB][pP]|*.[gG][iI][fF]|*.[bB][mM][pP]|*.[aA][vV][iI][fF]|*.[tT][iI][fF]|*.[tT][iI][fF][fF]) ;;
  *) exit 1 ;;
esac
for active in "$@"; do
  resolved=$(realpath -e -- "$active" 2>/dev/null || true)
  [ "$resolved" != "$image" ] || exit 1
done
exec gio trash -- "$image"
