#!/bin/bash
# tiruan.sh <map foto>: membangun untuk iPhone tiruan, membukanya, dan memotret layarnya.
set -e -o pipefail
F=$1; mkdir -p "$F"
source tools/ios/buka.sh
bangun iphonesimulator "generic/platform=iOS Simulator" ONLY_ACTIVE_ARCH=NO ARCHS="$(uname -m)"
ID=$(/usr/libexec/PlistBuddy -c "Print CFBundleIdentifier" "$APP/Info.plist")
HP=$(xcrun simctl list devices available -j | python3 -c "
import json,sys
d=[x for k,v in sorted(json.load(sys.stdin)['devices'].items()) if 'iOS' in k for x in v if x['name'].startswith('iPhone')]
p=[x for x in d if x['name'].endswith('Pro')] or d
print(p[-1]['udid']); print(p[-1]['name'], file=sys.stderr)")
xcrun simctl boot "$HP"; xcrun simctl bootstatus "$HP" -b | tail -n 1
xcrun simctl install "$HP" "$APP"
foto(){ xcrun simctl io "$HP" screenshot --mask=black "$F/$1.png" > /dev/null 2>&1; }
buka(){ SIMCTL_CHILD_UJI_BUKA=$1 xcrun simctl launch --terminate-running-process --stderr="$PWD/galat-${1:-awal}.log" "$HP" "$ID" > /dev/null; }
xcrun simctl launch --stderr="$PWD/galat-awal.log" "$HP" "$ID"
sleep 20; foto 1; sleep 15; foto 2
buka beranda; sleep 35; foto 3
buka laga; sleep 50; foto 4; sleep 20; foto 5
buka jelajah; sleep 60; foto 6; sleep 15; foto 7
xcrun simctl spawn "$HP" launchctl list | grep -i "$ID" && echo "MASIH JALAN" || echo "SUDAH MATI"
cat "$(xcrun simctl get_app_container "$HP" "$ID" data)/Documents/uji.txt" || true
xcrun simctl shutdown "$HP"      # supaya GitHub tidak menunggu prosesnya
for x in galat-*.log; do echo "--- $x"; tail -n 25 "$x"; done
find ~/Library/Logs/DiagnosticReports -newer proyek.tar.zst -name "*.ips" 2>/dev/null | head -n 2 | while read -r x; do echo "== $x"; head -c 6000 "$x"; done
