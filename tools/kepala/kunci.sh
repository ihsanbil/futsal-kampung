#!/usr/bin/env bash
# Berkas wajah (assets/kepala/) tidak boleh terbuka di GitHub (aturan Epic, lihat CREDITS.md). Yang disimpan hanya
# tools/kepala/kepala.terkunci, dan yang bisa membukanya hanya rakitan yang memegang rahasia KUNCI_RILIS.
#   kunci.sh tutup   assets/kepala -> kepala.terkunci (jalankan tiap kali isinya berubah)
#   kunci.sh buka    kepala.terkunci -> assets/kepala (dijalankan rakitan sebelum impor aset)
# Kuncinya turunan satu arah dari KUNCI_RILIS (HMAC-SHA256), jadi kunci rilisnya sendiri tidak dipakai langsung.
# Isi: 32 bita cap keaslian, lalu keluaran openssl aes-256-cbc.
set -euo pipefail
di="$(cd "$(dirname "$0")" && pwd)"; akar="$di/../.."; simpan="$di/kepala.terkunci"
if [ -z "${KUNCI_RILIS:-}" ]; then echo "::error::Rahasia KUNCI_RILIS wajib ada untuk membuka berkas wajah."; exit 1; fi
sementara="$(mktemp -d)"; trap 'rm -rf "$sementara"' EXIT
turunan() { python3 -I -c 'import base64,hashlib,hmac,os,sys; print(hmac.new(base64.b64decode(os.environ["KUNCI_RILIS"]), sys.argv[1].encode(), hashlib.sha256).hexdigest())' "futsal27/kepala/$1"; }
cap() { CAP="$(turunan cap)" python3 -I -c 'import hashlib,hmac,os,sys; sys.stdout.buffer.write(hmac.new(bytes.fromhex(os.environ["CAP"]), open(sys.argv[1],"rb").read(), hashlib.sha256).digest())' "$1"; }
SANDI_ASET="$(turunan isi)"; export SANDI_ASET
case "${1:-}" in
tutup)
	tar -C "$akar/assets" --sort=name --owner=0 --group=0 --mtime=@0 -cf - kepala | xz -9e -T1 > "$sementara/a"
	openssl enc -aes-256-cbc -pbkdf2 -iter 200000 -salt -pass env:SANDI_ASET -in "$sementara/a" -out "$sementara/b"
	{ cap "$sementara/b"; cat "$sementara/b"; } > "$simpan"
	echo "Terkunci: $(stat -c %s "$simpan") bita" ;;
buka)
	head -c 32 "$simpan" > "$sementara/c"; tail -c +33 "$simpan" > "$sementara/b"
	cap "$sementara/b" | cmp -s - "$sementara/c" || { echo "::error::Berkas wajah tidak cocok dengan KUNCI_RILIS."; exit 1; }
	openssl enc -d -aes-256-cbc -pbkdf2 -iter 200000 -pass env:SANDI_ASET -in "$sementara/b" | xz -d | tar -C "$akar/assets" -xf -
	echo "Berkas wajah terbuka: $(ls "$akar/assets/kepala" | wc -l) berkas" ;;
*) echo "pakai: kunci.sh tutup|buka"; exit 1 ;;
esac
