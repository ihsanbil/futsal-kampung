#!/usr/bin/env bash
# pasang.sh API: memasang .aab persis seperti Google Play (dipecah per HP), membuka game, memastikan gambarnya tampil,
# menekan tombol kembali, memotret layarnya. Layar yang tetap hitam dihitung gagal, bukan cuma game yang mati.
set -u
API=$1; BT="java -jar ${BUNDLETOOL:?}"; SDK=${ANDROID_HOME:?}; ALAT=$SDK/cmdline-tools/latest/bin
CITRA="system-images;android-$API;google_apis;x86_64"; PAKET=com.haqstudio.futsal27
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
# tombol bagikan meminjamkan videonya lewat alamat ini (scripts/bagikan.gd): namanya harus ikut nama paket
adb shell dumpsys package $PAKET | grep -q "$PAKET.fileprovider" && echo "PLAY alamat berbagi cocok" || { echo "PLAY GAGAL alamat berbagi"; exit 1; }
adb shell settings put secure immersive_mode_confirmations confirmed      # pesan "layar penuh" Android menutupi gamenya
adb shell settings put global hide_error_dialogs 1      # "Pixel Launcher isn't responding" milik HP tiruannya menutupi layar
adb logcat -G 8M; adb logcat -c; adb shell monkey -p $PAKET -c android.intent.category.LAUNCHER 1 > /dev/null 2>&1
foto() { adb exec-out screencap -p > "hasil/$API-$1.png"; }
hidup() { adb shell pidof $PAKET | tr -d '\r'; }
# banyaknya warna di layar: hitam atau satu warna berarti belum ada gambar. Prosesor tiruannya lambat, jadi ditunggu sampai 6 menit
warna() { python3 -c "from PIL import Image; import sys; print(len(set(Image.open(sys.argv[1]).convert('RGB').resize((160, 90)).getdata())))" "hasil/$API-$1.png" 2>/dev/null || echo 0; }
for i in $(seq 20); do [ -n "$(hidup)" ] && break; sleep 1; done      # prosesnya baru lahir sesudah beberapa detik
tampil=0; mulai=$SECONDS
while [ $((SECONDS - mulai)) -lt 360 ] && [ -n "$(hidup)" ]; do
  sleep 15; foto a
  [ "$(warna a)" -gt 400 ] && { tampil=1; echo "PLAY gambar tampil sesudah $((SECONDS - mulai)) detik"; break; }
done
[ $tampil = 1 ] || echo "PLAY GAGAL layar tidak menampilkan game ($(warna a) warna)"
sleep 60      # layar pembuka masih memuat arena; ketukan yang datang terlalu cepat jatuh ke sana
# seperti pemain baru: Main offline, buat tim, buat pemain, Belajar main (lapangan dan pemain 3D). Letaknya bagian dari lebar dan tinggi layar
read -r L P <<< "$(adb shell wm size | tail -1 | tr -d '\r' | sed 's/.*: //; s/x/ /')"; [ "$L" -lt "$P" ] && { X=$P; Y=$L; } || { X=$L; Y=$P; }
ketuk() { adb shell input tap $((X * $1 / 1000)) $((Y * $2 / 1000)); sleep ${3:-6}; }
# bagian layar yang berubah sesudah diketuk, dan bagian yang berwarna lantai kayu lapangan (dalam persen)
beda() { python3 -c "from PIL import Image, ImageChops; import sys; a, b = [Image.open('hasil/$API-' + x + '.png').convert('L').resize((160, 90)) for x in sys.argv[1:]]; print(sum(v > 24 for v in ImageChops.difference(a, b).getdata()) // 144)" "$1" "$2" 2>/dev/null || echo 0; }
kayu() { python3 -c "from PIL import Image; import sys; d = list(Image.open('hasil/$API-' + sys.argv[1] + '.png').convert('RGB').resize((160, 90)).getdata()); print(sum(r > 150 and 90 < g < 200 and b < 140 and r - b > 50 for r, g, b in d) // 144)" "$1" 2>/dev/null || echo 0; }
foto a
for i in 1 2 3 4 5; do ketuk 255 860 12; foto b; [ "$(beda a b)" -ge 12 ] && break; done; echo "PLAY layar buat tim: berubah $(beda a b)% pada ketukan ke-$i"
ketuk 200 312; adb shell input text Uji; sleep 3; ketuk 863 917; ketuk 863 917
ketuk 200 312; adb shell input text Asep; sleep 3; ketuk 863 917; ketuk 863 917; foto c
ketuk 863 917 60; foto d; lantai=$(kayu d); echo "PLAY lantai lapangan di layar: $lantai%"
[ "$lantai" -ge 15 ] && echo "PLAY masuk laga" || echo "PLAY GAGAL tidak sampai laga"
selamat=0; [ -n "$(hidup)" ] && { selamat=1; echo "PLAY hidup"; } || echo "PLAY GAGAL mati"
adb shell input keyevent BACK; sleep 8; foto e
adb logcat -d > hasil/log.txt
echo "PLAY --- pesan Godot"; grep -E " godot  *:| Godot  *:" hasil/log.txt | cut -c32-300 | awk '!ada[$0]++' | head -90
if [ $selamat = 0 ]; then      # sebab matinya, berurutan
  echo "PLAY --- yang mematikan"; grep -E "F DEBUG|F libc|ndk_translation|berberis|lowmemorykiller|lmkd|am_proc_died|has died|Fatal signal" hasil/log.txt | cut -c1-200 | head -50
fi
D=""
for f in hasil/$API-*.png; do
  convert "$f" -resize 1400x -quality 78 k.jpg 2>/dev/null || python3 -c "from PIL import Image; Image.open('$f').convert('RGB').save('k.jpg')"
  python3 -c "import base64,json; json.dump({'encoding':'base64','content':base64.b64encode(open('k.jpg','rb').read()).decode()}, open('k.json','w'))"
  D="$D $(basename "$f" .png)=$(gh api "repos/$GITHUB_REPOSITORY/git/blobs" --input k.json --jq .sha)"
done
echo "PLAY foto$D"
[ $selamat = 1 ] && [ $tampil = 1 ] && [ "$lantai" -ge 15 ]
