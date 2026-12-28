#!/bin/sh
# One directory only. NUL-delimited paths handle spaces, quotes and newlines.
set -eu
root=$(realpath -e -- "$1")
directory=$(realpath -e -- "${2:-$1}")
case "$directory" in "$root"|"${root%/}"/*) ;; *) exit 1 ;; esac
[ -d "$directory" ] || exit 1
[ -r "$directory" ] && [ -x "$directory" ] || exit 1
printf 'root\000%s\000directory\000%s\000' "$root" "$directory"
for image in "$directory"/*; do
  [ ! -L "$image" ] || continue
  if [ -d "$image" ]; then
    printf 'folder\000%s\000' "$image"
    continue
  fi
  [ -f "$image" ] || continue
  case "$image" in
    *.[jJ][pP][gG]|*.[jJ][pP][eE][gG]|*.[pP][nN][gG]|*.[wW][eE][bB][pP]|*.[gG][iI][fF]|*.[bB][mM][pP]|*.[aA][vV][iI][fF]|*.[tT][iI][fF]|*.[tT][iI][fF][fF])
      [ -s "$image" ] && printf 'image\000%s\000' "$image"
      ;;
  esac
done
exit 0
