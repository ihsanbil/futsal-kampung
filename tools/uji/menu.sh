#!/bin/bash
# menu.sh layar... : foto layar menu ke $KERJA/menu/. Contoh: R=1920x864 tools/uji/menu.sh beranda vs vs:bebas:1 susunan
. "$(dirname "$0")/_awal.sh"
mkdir -p "$KERJA/menu"
for l in "$@"; do ( H=$(rumah m${l//:/}); HOME=$H XDG_DATA_HOME=$H DATAR=1 LAYAR=$l FOTO_DIR="$KERJA/menu" timeout ${W:-58} xvfb-run -a -s "-screen 0 1920x1080x24" "$GODOT" --path . --rendering-method gl_compatibility --rendering-driver opengl3 --resolution ${R:-1280x576} res://tests/menu.tscn 2>&1 | grep -E "SCRIPT|gd:" | head -5 ) & done; wait
ls "$KERJA/menu"
