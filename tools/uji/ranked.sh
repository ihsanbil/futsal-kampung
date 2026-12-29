#!/bin/bash
# ranked.sh [satu]: dua game dan satu server lokal, antre ranked sampai poin berubah. "satu": hanya satu pemain menekan SIAP.
. "$(dirname "$0")/_awal.sh"
K="$KERJA/ranked$1"; rm -rf "$K"; mkdir -p "$K"; P=${PORT_UJI:-3231}
PORT_UJI=$P SURAT_UJI="$K/surat" DATA_UJI="$K/db.json" node tests/server_uji.mjs > "$K/server" 2>&1 & SRV=$!
trap 'kill $SRV' EXIT
for i in $(seq 40); do grep -q SIAP "$K/server" && break; sleep 0.2; done
for p in a b; do ( H=$(rumah rk$1$p); HOME=$H XDG_DATA_HOME=$H PERAN=$p SIAPA=$1 SURAT_UJI="$K/surat" FUTSAL_SERVER=http://127.0.0.1:$P FOTO=$FOTO \
  timeout ${LAMA:-230} ${LAYAR:-"$GODOT" --headless} --path . res://tests/ranked_dua.tscn > "$K/log_$p" 2>&1; grep -E "RANKED|GAGAL|SCRIPT|Parse" -A2 "$K/log_$p" | head -30 ) & X="$X $!"; done
wait $X
grep -q "RANKED a OK" "$K/log_a" && grep -q "RANKED b OK" "$K/log_b"
