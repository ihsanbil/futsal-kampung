#!/usr/bin/env bash
# pasang.sh API: memasang .aab persis seperti Google Play (dipecah per HP), membuka game, memastikan gambarnya tampil,
# menekan tombol kembali, memotret layarnya. Layar yang tetap hitam dihitung gagal, bukan cuma game yang mati.
set -u
API=$1; BT="java -jar ${BUNDLETOOL:?}"; SDK=${ANDROID_HOME:?}; ALAT=$SDK/cmdline-tools/latest/bin
CITRA="system-images;android-$API;google_apis;x86_64"; PAKET=com.ihsanbil.futsalkampung
export ANDROID_AVD_HOME=$HOME/.android/avd; mkdir -p hasil "$ANDROID_AVD_HOME"
(yes | $ALAT/sdkmanager --licenses; $ALAT/sdkmanager --install emulator platform-tools "$CITRA") > hasil/sdk.txt 2>&1
echo no | $ALAT/avdmanager create avd -n uji -k "$CITRA" -d pixel_6 --force > /dev/null || exit 1
$SDK/emulator/emulator -avd uji -no-window -no-audio -no-boot-anim -no-snapshot -gpu ${GPU:-swangle_indirect} -memory 6144 -cores 4 -partition-size 10240 > hasil/emulator.txt 2>&1 &
PATH=$SDK/platform-tools:$PATH
timeout 300 bash -c 'adb wait-for-device; until [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d "\r")" = 1 ]; do sleep 3; done' || { echo "PLAY tiruan tidak menyala"; exit 1; }
sleep 8
$BT build-apks --bundle=futsal-27.aab --output=set.apks --connected-device --adb="$SDK/platform-tools/adb" --ks=uji.keystore --ks-pass=pass:android --ks-key-alias=androiddebugkey --key-pass=pass:android || exit 1
unzip -l set.apks | grep apk
$BT get-size total --apks=set.apks | tr '\n' ' ' | sed 's/^/PLAY ukuran unduhan (bita): /'; echo
$BT install-apks --apks=set.apks --adb="$SDK/platform-tools/adb" && echo "PLAY terpasang di API $API: $(adb shell dumpsys package $PAKET | grep -m1 versionName | tr -d ' \r')" || { echo "PLAY GAGAL pasang"; exit 1; }
adb shell settings put secure immersive_mode_confirmations confirmed      # pesan "layar penuh" Android menutupi gamenya
adb logcat -G 8M; adb logcat -c; adb shell monkey -p $PAKET -c android.intent.category.LAUNCHER 1 > /dev/null 2>&1
foto() { adb exec-out screencap -p > "hasil/$API-$1.png"; }
hidup() { adb shell pidof $PAKET | tr -d '\r'; }
# banyaknya warna di layar: hitam atau satu warna berarti belum ada gambar. Prosesor tiruannya lambat, jadi ditunggu sampai 6 menit
warna() { python3 -c "from PIL import Image; import sys; print(len(set(Image.open(sys.argv[1]).convert('RGB').resize((160, 90)).getdata())))" "hasil/$API-$1.png" 2>/dev/null || echo 0; }
tampil=0; mulai=$SECONDS
while [ $((SECONDS - mulai)) -lt 360 ] && [ -n "$(hidup)" ]; do
  sleep 15; foto a
  [ "$(warna a)" -gt 400 ] && { tampil=1; echo "PLAY gambar tampil sesudah $((SECONDS - mulai)) detik"; break; }
done
[ $tampil = 1 ] || echo "PLAY GAGAL layar tidak menampilkan game ($(warna a) warna)"
sleep 45; foto b; echo "PLAY warna layar: $(warna b)"
[ -n "$(hidup)" ] && echo "PLAY hidup" || echo "PLAY GAGAL mati"
adb shell input tap 1200 540; sleep 15; foto c
adb shell input keyevent BACK; sleep 12; foto d
[ -n "$(hidup)" ] && echo "PLAY hidup sesudah tombol kembali" || echo "PLAY tertutup sesudah tombol kembali"
adb logcat -d > hasil/log.txt
echo "PLAY --- pesan Godot"; grep -E " godot  *:| Godot  *:" hasil/log.txt | cut -c32-300 | awk '!ada[$0]++' | head -90
if [ -z "$(hidup)" ]; then      # sebab matinya, berurutan
  echo "PLAY --- yang mematikan"; grep -E "F DEBUG|F libc|ndk_translation|berberis|lowmemorykiller|lmkd|am_proc_died|has died|Fatal signal" hasil/log.txt | cut -c1-200 | head -50
fi
D=""
for f in hasil/$API-*.png; do
  convert "$f" -resize 1400x -quality 78 k.jpg 2>/dev/null || python3 -c "from PIL import Image; Image.open('$f').convert('RGB').save('k.jpg')"
  python3 -c "import base64,json; json.dump({'encoding':'base64','content':base64.b64encode(open('k.jpg','rb').read()).decode()}, open('k.json','w'))"
  D="$D $(basename "$f" .png)=$(gh api "repos/$GITHUB_REPOSITORY/git/blobs" --input k.json --jq .sha)"
done
echo "PLAY foto$D"
[ -n "$(hidup)" ] && [ $tampil = 1 ]
