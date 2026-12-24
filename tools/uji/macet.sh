#!/bin/bash
# macet.sh : laga komputer lawan komputer, gagal kalau permainan berhenti terlalu lama
. "$(dirname "$0")/_awal.sh"
for g in 0 1 2; do ( H=$(rumah c$g); HOME=$H XDG_DATA_HOME=$H BENIH=${1:-1} BAGIAN=$g timeout 60 "$GODOT" --headless --fixed-fps 60 --path . res://tests/macet.tscn 2>&1 | grep "MACET\|SCRIPT\|terlalu lama" | head -5 ) & done; wait
