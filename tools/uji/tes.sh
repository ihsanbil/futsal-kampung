#!/bin/bash
# tes.sh nama... : periksa salah tulis di semua skrip, lalu jalankan tes yang disebut bersamaan (tanpa layar).
# Kode 0 berarti lulus. Semua tes: jauh jaga lancar atur otak tapak mulus tangan suara komentar ulangan aksi aturan kartu gaya tes
. "$(dirname "$0")/_awal.sh"
o=$(timeout 90 "$GODOT" --headless --path . --import 2>&1 | grep -E "SCRIPT|Parse" -A1 | head -12)
[ -n "$o" ] && { echo "$o"; exit 1; }
for n in "$@"; do ( H=$(rumah $n); s=$SECONDS; HOME=$H XDG_DATA_HOME=$H DETIK=20 timeout ${T:-110} "$GODOT" --headless --fixed-fps 60 --path . res://tests/$n.tscn > "$KERJA/uji-$n.txt" 2>&1; echo "== $n kode $? $((SECONDS-s)) dtk" ) & done; wait
grep -hE "SCRIPT ERROR|Parse Error|Invalid|GAGAL|res://" "$KERJA"/uji-*.txt | grep -v "Parse JSON" | sort | uniq -c | sort -rn | head -12
