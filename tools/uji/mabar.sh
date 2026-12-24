#!/bin/bash
# mabar.sh 0 (lawan teman) atau 1 (satu tim): dua game sekaligus lewat jaringan lokal. JANGAN jalankan 0 dan 1 bersamaan.
. "$(dirname "$0")/_awal.sh"
J=${1:-0}; mkdir -p "$KERJA/mb$J"
for p in tuan tamu; do ( H=$(rumah mb$p); HOME=$H XDG_DATA_HOME=$H PERAN=$p JENIS=$J CATAT="$KERJA/mb$J" timeout 100 "$GODOT" --headless --path . res://tests/mabar.tscn 2>&1 | grep -E "MABAR|GAGAL|SCRIPT|gd:" | sed "s/^/[$p] /" | head -20 ) & done; wait
python3 tests/mabar.py "$KERJA/mb$J"
