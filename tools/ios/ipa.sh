#!/bin/bash
# ipa.sh: proyek Xcode -> futsal-27-<versi>-iphone.ipa tanpa tanda tangan.
set -e -o pipefail
source tools/ios/buka.sh
bangun iphoneos "generic/platform=iOS"
/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" -c "Print CFBundleIdentifier" -c "Print MinimumOSVersion" "$APP/Info.plist"
lipo -info "$APP/$(/usr/libexec/PlistBuddy -c 'Print CFBundleExecutable' "$APP/Info.plist")"
V=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" "$APP/Info.plist")
mkdir Payload && cp -R "$APP" Payload/ && rm -rf Payload/*.app/_CodeSignature
zip -qry "futsal-27-$V-iphone.ipa" Payload
ls -la ./*.ipa; echo "::notice title=ipa::$(ls ./*.ipa) $(stat -f %z ./*.ipa) $(shasum -a 256 ./*.ipa | cut -c1-64)"
