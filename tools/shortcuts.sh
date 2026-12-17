#!/bin/bash
# Super+G is KWin's "Grid View" by default, and the page switcher needs it.
#   shortcuts.sh take     move Grid View to Super+Shift+G, if it is on Super+G
#   shortcuts.sh restore  move Grid View back to Super+G
set -euo pipefail

# Qt key codes: Meta 0x10000000, Shift 0x02000000, G 0x47.
SUPER_G=$((0x10000000 | 0x47))
SUPER_SHIFT_G=$((0x12000000 | 0x47))

accel() {
    busctl --user call org.kde.kglobalaccel /kglobalaccel org.kde.KGlobalAccel "$@"
}
# Prints the keys as busctl arguments, e.g. "1 4 268435527 0 0 0".
current() { accel shortcutKeys as 4 kwin "Grid View" "" "" | sed 's/^a(ai) //'; }
bind() { accel setForeignShortcutKeys "asa(ai)" 4 kwin "Grid View" "" "" 1 4 "$1" 0 0 0 >/dev/null; }

case "${1:-}" in
take)    [[ "$(current)" != "1 4 $SUPER_G 0 0 0" ]] || bind "$SUPER_SHIFT_G" ;;
restore) [[ "$(current)" != "1 4 $SUPER_SHIFT_G 0 0 0" ]] || bind "$SUPER_G" ;;
*)       echo "usage: $0 take|restore" >&2; exit 2 ;;
esac
