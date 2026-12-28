#!/bin/sh
# One directory only. NUL-delimited paths handle spaces, quotes and newlines.
set -eu
directory=$(realpath -e -- "$1")
[ -d "$directory" ] || exit 1
[ -r "$directory" ] && [ -x "$directory" ] || exit 1
for image in "$directory"/*; do
  [ -f "$image" ] && [ ! -L "$image" ] || continue
  case "$image" in
    *.[jJ][pP][gG]|*.[jJ][pP][eE][gG]|*.[pP][nN][gG]|*.[wW][eE][bB][pP]|*.[gG][iI][fF]|*.[bB][mM][pP]|*.[aA][vV][iI][fF]|*.[tT][iI][fF]|*.[tT][iI][fF][fF])
      [ -s "$image" ] && printf '%s\000' "$image"
      ;;
  esac
done
exit 0
