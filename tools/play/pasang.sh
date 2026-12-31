#!/usr/bin/env bash
# pasang.sh API: memasang .aab persis seperti Google Play (dipecah per HP), membuka game, menekan tombol kembali, memotret layarnya.
set -u
API=$1; BT="java -jar ${BUNDLETOOL:?}"; SDK=${ANDROID_HOME:?}; ALAT=$SDK/cmdline-tools/latest/bin
CITRA="system-images;android-$API;google_apis;x86_64"; PAKET=com.ihsanbil.futsalkampung
export ANDROID_AVD_HOME=$HOME/.android/avd; mkdir -p hasil "$ANDROID_AVD_HOME"
(yes | $ALAT/sdkmanager --licenses; $ALAT/sdkmanager --install emulator platform-tools "$CITRA") > hasil/sdk.txt 2>&1
echo no | $ALAT/avdmanager create avd -n uji -k "$CITRA" -d pixel_6 --force > /dev/null || exit 1
$SDK/emulator/emulator -avd uji -no-window -no-audio -no-boot-anim -no-snapshot -gpu swiftshader_indirect -memory 6144 -cores 4 -partition-size 10240 > hasil/emulator.txt 2>&1 &
PATH=$SDK/platform-tools:$PATH
timeout 300 bash -c 'adb wait-for-device; until [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d "\r")" = 1 ]; do sleep 3; done' || { echo "PLAY tiruan tidak menyala"; exit 1; }
sleep 8
$BT build-apks --bundle=futsal-27.aab --output=set.apks --connected-device --adb="$SDK/platform-tools/adb" --ks=uji.keystore --ks-pass=pass:android --ks-key-alias=androiddebugkey --key-pass=pass:android || exit 1
unzip -l set.apks | grep apk
$BT get-size total --apks=set.apks | tr '\n' ' ' | sed 's/^/PLAY ukuran unduhan (bita): /'; echo
$BT install-apks --apks=set.apks --adb="$SDK/platform-tools/adb" && echo "PLAY terpasang di API $API: $(adb shell dumpsys package $PAKET | grep -m1 versionName | tr -d ' \r')" || { echo "PLAY GAGAL pasang"; exit 1; }
adb logcat -c; adb shell monkey -p $PAKET -c android.intent.category.LAUNCHER 1 > /dev/null 2>&1
foto() { adb exec-out screencap -p > "hasil/$API-$1.png"; }
hidup() { adb shell pidof $PAKET | tr -d '\r'; }
sleep 60; foto a; sleep 60; foto b
[ -n "$(hidup)" ] && echo "PLAY hidup sesudah 2 menit" || echo "PLAY GAGAL mati"
adb shell input tap 1200 540; sleep 15; foto c
adb shell input keyevent BACK; sleep 12; foto d
[ -n "$(hidup)" ] && echo "PLAY hidup sesudah tombol kembali" || echo "PLAY tertutup sesudah tombol kembali"
adb logcat -d > hasil/log.txt
if [ -z "$(hidup)" ]; then      # sebab matinya, berurutan
  echo "PLAY --- pesan Godot"; grep -E " godot  *:| Godot  *:" hasil/log.txt | cut -c1-260 | head -60
  echo "PLAY --- yang mematikan"; grep -E "F DEBUG|F libc|lowmemorykiller|lmkd|am_proc_died|has died|Process .*exited|Fatal signal" hasil/log.txt | cut -c1-200 | head -50
fi
grep -E "godot|FATAL|AndroidRuntime" hasil/log.txt | grep -iE "error|fatal|exception|crash" | cut -c1-220 | sort | uniq -c | sort -rn | head -20
grep -iE "Godot Engine|OpenGL API|GLES|Vulkan" hasil/log.txt | cut -c1-200 | head -5
D=""
for f in hasil/$API-*.png; do
  convert "$f" -resize 1400x -quality 78 k.jpg 2>/dev/null || python3 -c "from PIL import Image; Image.open('$f').convert('RGB').save('k.jpg')"
  python3 -c "import base64,json; json.dump({'encoding':'base64','content':base64.b64encode(open('k.jpg','rb').read()).decode()}, open('k.json','w'))"
  D="$D $(basename "$f" .png)=$(gh api "repos/$GITHUB_REPOSITORY/git/blobs" --input k.json --jq .sha)"
done
echo "PLAY foto$D"
[ -n "$(hidup)" ]
