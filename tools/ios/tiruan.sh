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
xcrun simctl launch --stdout="$PWD/game.log" --stderr="$PWD/galat.log" "$HP" "$ID"
for t in 10 15 20 30; do
  sleep "$t"; n=$((n + 1)); xcrun simctl io "$HP" screenshot --mask=black "$F/$n.png" > /dev/null 2>&1
done
xcrun simctl spawn "$HP" launchctl list | grep -i "$ID" && echo "MASIH JALAN" || echo "SUDAH MATI"
echo "--- game"; tail -n 60 game.log; echo "--- galat"; tail -n 60 galat.log
find ~/Library/Logs/DiagnosticReports -newer proyek.tar.zst -name "*.ips" 2>/dev/null | head -n 2 | while read -r x; do echo "== $x"; head -c 6000 "$x"; done
