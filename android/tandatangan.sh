#!/usr/bin/env bash
# Pindah ke kunci rilis pribadi tanpa membuat pemain pasang ulang.
#
# APK sampai 1.1.3 ditandatangani android/debug.keystore yang ada di repo.
# Skrip ini menandatangani ulang APK dengan kunci lama + kunci rilis:
# Android 9 ke atas memakai kunci rilis dan menerima update di atas versi
# lama lewat bukti pindah kunci (android/silsilah.bin, bukan rahasia),
# Android 7 dan 8 belum mengenal pindah kunci jadi tetap memakai yang lama.
#
# Butuh dua rahasia GitHub Actions: KUNCI_RILIS (isi kunci-rilis.p12 dalam
# base64) dan KUNCI_RILIS_SANDI. Bila hilang, rakitan sengaja gagal: sekali
# kunci rilis dipakai, semua rilis berikutnya wajib memakainya juga, dan
# kunci yang hilang tidak bisa dibuat ulang.
#
# Jangan mengekspor langsung dengan kunci rilis tanpa skrip ini: tanpa bukti
# pindah kunci, Android menolak memasangnya di atas versi lama.
set -euo pipefail
apk="$1"
di="$(cd "$(dirname "$0")" && pwd)"
if [ -z "${KUNCI_RILIS:-}" ] || [ -z "${KUNCI_RILIS_SANDI:-}" ]; then
  echo "::error::Rahasia KUNCI_RILIS dan KUNCI_RILIS_SANDI wajib dipasang di GitHub Actions."
  exit 1
fi
kunci="$(mktemp)"
trap 'rm -f "$kunci"' EXIT
printf '%s' "$KUNCI_RILIS" | base64 -d > "$kunci"
alat="${APKSIGNER:-$(ls -d "${ANDROID_SDK_ROOT}"/build-tools/*/ | sort -V | tail -1)apksigner}"
$alat sign \
  --ks "$di/debug.keystore" --ks-key-alias androiddebugkey --ks-pass pass:android \
  --next-signer --ks "$kunci" --ks-key-alias futsal27 --ks-pass env:KUNCI_RILIS_SANDI \
  --lineage "$di/silsilah.bin" --rotation-min-sdk-version 28 "$apk"
rm -f "$apk.idsig"
$alat verify --print-certs --min-sdk-version 28 "$apk" | grep "CN=FUTSAL 27" > /dev/null \
  || { echo "APK tidak memakai kunci rilis"; exit 1; }
echo "APK memakai kunci rilis."
