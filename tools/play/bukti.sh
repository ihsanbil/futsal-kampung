#!/usr/bin/env bash
# bukti.sh KODE keluaran.apk [rilis|lama]: APK kosong untuk membuktikan nama paket versi web milik kita, diminta Play
# Console di halaman Android developer verification. Bukan rilis, jangan dibagikan.
# KODE harus disalin pemilik dari Play Console miliknya: kode milik orang lain berarti menyerahkan nama paketnya.
# Kunci rilis dari KUNCI_BERKAS (p12) dan KUNCI_RILIS_SANDI, kunci lama dari android/debug.keystore.
set -euo pipefail
kode="$1"; keluar="$(realpath -m "$2")"; kunci="${3:-rilis}"; di="$(cd "$(dirname "$0")/../.." && pwd)"
[[ "$kode" =~ ^[A-Za-z0-9_=:.+/-]{6,400}$ ]] || { echo "kodenya tidak wajar, salin lagi"; exit 1; }
A="${ALAT_ANDROID:?folder build-tools}"; K="$(mktemp -d)"; trap 'rm -rf "$K"' EXIT
mkdir -p "$K/assets"; printf '%s' "$kode" > "$K/assets/adi-registration.properties"
cat > "$K/AndroidManifest.xml" <<'X'
<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="com.ihsanbil.futsalkampung" android:versionCode="1" android:versionName="bukti">
  <uses-sdk android:minSdkVersion="24" android:targetSdkVersion="35"/>
  <application android:label="FUTSAL 27" android:hasCode="false"/>
</manifest>
X
"$A/aapt2" link -o "$K/a.apk" --manifest "$K/AndroidManifest.xml" -I "${ANDROID_JAR:?android.jar}" -A "$K/assets"
"$A/zipalign" -f 4 "$K/a.apk" "$keluar"
if [ "$kunci" = lama ]; then t=(--ks "$di/android/debug.keystore" --ks-key-alias androiddebugkey --ks-pass pass:android)
else t=(--ks "${KUNCI_BERKAS:?}" --ks-key-alias futsal27 --ks-pass env:KUNCI_RILIS_SANDI); fi
"$A/apksigner" sign "${t[@]}" --v1-signing-enabled true --v2-signing-enabled true "$keluar"; rm -f "$keluar.idsig"
"$A/apksigner" verify --print-certs "$keluar" | grep -iE "SHA-256" | head -1
[ "$(unzip -p "$keluar" assets/adi-registration.properties)" = "$kode" ] && echo "kode terpasang"
