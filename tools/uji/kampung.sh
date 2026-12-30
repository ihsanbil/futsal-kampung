#!/bin/bash
# kampung.sh: ketemu pemain online di Jelajah Kampung, dua game dan satu server lokal. Jalankan sendirian.
. "$(dirname "$0")/_awal.sh"
K="$KERJA/kampung"; rm -rf "$K"; mkdir -p "$K"; P=${PORT_UJI:-3241}
PORT_UJI=$P SURAT_UJI="$K/surat" DATA_UJI="$K/db.json" node tests/server_uji.mjs > "$K/server" 2>&1 & SRV=$!
trap 'kill $SRV' EXIT
for i in $(seq 40); do grep -q SIAP "$K/server" && break; sleep 0.2; done
node tests/regu_akun.mjs http://127.0.0.1:$P "$K/surat" "$K"
for p in 0 1; do ( H=$(rumah kampung$p); HOME=$H XDG_DATA_HOME=$H PERAN=$p CATAT="$K" FUTSAL_SERVER=http://127.0.0.1:$P \
  timeout 110 "$GODOT" --headless --path . res://tests/kampung_online.tscn > "$K/log_$p" 2>&1; grep -E "KAMPUNG|SCRIPT|Parse" -A2 "$K/log_$p" | head -60 ) & X="$X $!"; done
wait $X
[ "$(grep -l "SELESAI salah=0" "$K"/log_? | wc -l)" = 2 ]
