#!/usr/bin/env bash
# aab.sh: merakit berkas .aab untuk Google Play. Rangka Android diambil dari template resmi Godot,
# lalu disetel supaya memenuhi syarat Play: target Android 16 (API 36) dan aset di kantong terpisah.
# Butuh KUNCI_RILIS dan KUNCI_RILIS_SANDI, sama seperti APK. Hasil: build/futsal-27.aab
set -euo pipefail
tpl="$HOME/.local/share/godot/export_templates/${GODOT_TAG/-/.}"
rm -rf android/build && mkdir -p android/build build
unzip -q "$tpl/android_source.zip" -d android/build
touch android/build/.gdignore; printf '%s' "${GODOT_TAG/-/.}" > android/.build_version

python3 - <<'P'
import re
def ganti(f, lama, baru):
    t = open(f).read()
    assert len(re.findall(lama, t)) == 1, (f, lama)
    open(f, "w").write(re.sub(lama, baru, t))
B = "android/build/"
ganti(B + "config.gradle", r"compileSdk( +): 35", r"compileSdk\1: 36")
ganti(B + "config.gradle", r"androidGradlePlugin: '8\.6\.1'", "androidGradlePlugin: '8.9.1'")      # yang pertama mengenal API 36
# Android 16 mengabaikan tombol kembali gaya lama kalau target 36, padahal game memakainya untuk mundur di menu
ganti(B + "AndroidManifest.xml", r'android:appCategory="game"', 'android:appCategory="game"\n        android:enableOnBackInvokedCallback="false"')
P

kunci="$(mktemp)"; trap 'rm -f "$kunci"' EXIT
printf '%s' "$KUNCI_RILIS" | base64 -d > "$kunci"
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$kunci" GODOT_ANDROID_KEYSTORE_RELEASE_USER=futsal27
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$KUNCI_RILIS_SANDI"
godot --headless --path . --export-release "Android Play AAB" build/futsal-27.aab > rakit.log 2>&1 || true
grep -iE "error|warning:|BUILD|failed|DONE" rakit.log | grep -vF "$KUNCI_RILIS_SANDI" | sort | uniq -c | sort -rn | head -40
test -s build/futsal-27.aab
