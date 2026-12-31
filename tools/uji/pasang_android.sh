#!/bin/bash
# pasang_android.sh API : memasang APK terbitan di Android tiruan, lalu mencatat jawaban Android apa adanya.
# Yang dicoba: pasang bersih, menimpa versi lama, berkas yang rusak satu bita, dan berkas yang terpotong.
set -u
API=$1; BARU=${BARU:-1.3.0}; LAMA=${LAMA:-1.0.2}
SDK=${ANDROID_HOME:?}; ALAT=$SDK/cmdline-tools/latest/bin; CITRA="system-images;android-$API;google_apis;x86_64"
RILIS=https://github.com/ihsanbil/futsal-kampung/releases/download
export ANDROID_AVD_HOME=$HOME/.android/avd; mkdir -p hasil apk $ANDROID_AVD_HOME; HASIL=hasil/hasil.txt; : > $HASIL
catat() { echo "$*" | tee -a $HASIL; }

for v in $BARU $LAMA; do curl -fsSL --retry 3 -o apk/$v.apk $RILIS/v$v/futsal-27-$v.apk & done
(yes | $ALAT/sdkmanager --licenses; $ALAT/sdkmanager --install emulator platform-tools "$CITRA") > hasil/sdk.txt 2>&1
wait
ls -l apk; test -s apk/$BARU.apk || exit 1
echo no | $ALAT/avdmanager create avd -n uji -k "$CITRA" --force > /dev/null || exit 1
$SDK/emulator/emulator -avd uji -no-window -no-audio -no-boot-anim -no-snapshot -gpu swiftshader_indirect -memory 4096 -partition-size 8192 > hasil/emulator.txt 2>&1 &
PATH=$SDK/platform-tools:$PATH
timeout 300 bash -c 'adb wait-for-device; until [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d "\r")" = 1 ]; do sleep 3; done' || { catat "tiruan tidak menyala"; tail -25 hasil/emulator.txt; exit 1; }
sleep 10
catat "Android $(adb shell getprop ro.build.version.release | tr -d '\r') (API $API), program yang diterima: $(adb shell getprop ro.product.cpu.abilist | tr -d '\r')"

PAKET=com.ihsanbil.futsalkampung
pasang() { adb install -r "$1" 2>&1 | grep -vE "^Performing|^$" | tail -2 | tr '\n' ' '; }
versi() { adb shell dumpsys package $PAKET | grep -m1 versionName | tr -d ' \r'; }
buang() { adb uninstall $PAKET > /dev/null 2>&1; }

bersih=$(pasang apk/$BARU.apk); catat "pasang bersih $BARU: $bersih $(versi)"; buang
[ -s apk/$LAMA.apk ] && { catat "pasang $LAMA: $(pasang apk/$LAMA.apk) $(versi)"; timpa=$(pasang apk/$BARU.apk); catat "menimpa $LAMA dengan $BARU: $timpa $(versi)"; catat "kembali ke $LAMA: $(pasang apk/$LAMA.apk)"; buang; }

# berkas rusak: satu bita di tengah, seperti unduhan yang tercampur; berkas terpotong: hanya 90 persen
cp apk/$BARU.apk apk/rusak.apk; b=$(stat -c %s apk/rusak.apk); printf '\x55\xaa\x55' | dd of=apk/rusak.apk bs=1 seek=$((b / 2)) conv=notrunc status=none
head -c $((b * 9 / 10)) apk/$BARU.apk > apk/potong.apk
catat "berkas rusak: $(pasang apk/rusak.apk)"; buang
catat "berkas terpotong: $(pasang apk/potong.apk)"; buang

# tulisan yang dilihat orang di layarnya
if [ $API -ge 30 ]; then
  adb root > /dev/null 2>&1; sleep 4; adb wait-for-device
  for n in rusak potong; do
    adb push apk/$n.apk /sdcard/Download/$n.apk > /dev/null 2>&1
    adb shell am start -a android.intent.action.VIEW -t application/vnd.android.package-archive --grant-read-uri-permission \
      -d "content://com.android.externalstorage.documents/document/primary%3ADownload%2F$n.apk" > hasil/buka-$n.txt 2>&1
    for i in 1 2 3 4 5 6 7 8 9 10; do
      sleep 5; adb shell uiautomator dump /sdcard/l.xml > /dev/null 2>&1; adb shell cat /sdcard/l.xml > hasil/l.xml 2>/dev/null
      kata=$(grep -oE 'text="[^"]+"' hasil/l.xml | cut -d'"' -f2 | tr '\n' '|')
      grep -qiE "invalid|not installed|problem|parsing" <<< "$kata" && break
      titik=$(grep -oE 'text="(Install|Update|Continue|Settings)"[^>]*bounds="\[[0-9]+,[0-9]+\]\[[0-9]+,[0-9]+\]"' hasil/l.xml | head -1 | grep -oE '[0-9]+' | tail -4 | tr '\n' ' ')
      [ -n "$titik" ] && { set -- $titik; adb shell input tap $((($1 + $3) / 2)) $((($2 + $4) / 2)); }
    done
    catat "layar untuk berkas $n: $kata"
    adb exec-out screencap -p > hasil/layar-$n.png; adb shell input keyevent HOME
  done
fi

# Hasil yang wajib: tanda tangan diterima. Di bawah 30 penolakannya hanya boleh soal jenis prosesor tiruan.
if [ $API -ge 30 ]; then grep -q Success <<< "$bersih" && grep -q Success <<< "${timpa:-Success}"
else grep -qE "Success|NO_MATCHING_ABIS" <<< "$bersih"; fi || { catat "GAGAL"; exit 1; }
catat "LULUS"
