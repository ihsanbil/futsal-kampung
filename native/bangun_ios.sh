#!/bin/bash
# bangun_ios.sh [folder kerja]: seperti bangun.sh, tetapi untuk iPhone. Dijalankan di Mac dengan Xcode.
# Hasilnya assets/video/perekam.xcframework (pustaka diam, disatukan Xcode ke dalam gamenya).
set -e
SINI=$(cd "$(dirname "$0")" && pwd); TUJUAN="$SINI/../assets/video/perekam.xcframework"; K=${1:-/tmp/futsal27-video-ios}
mkdir -p "$K/h264" "$K/aac"
ambil(){ [ -s "$K/$1" ] || curl -fsSL -o "$K/$1" "http://archive.ubuntu.com/ubuntu/pool/universe/$2/$1"; echo "$3  $K/$1" | shasum -a 256 -c --quiet -; }
ambil openh264_2.4.1+dfsg.orig.tar.xz o/openh264 4cd1276d73cf2807a886b0910771e1f202b957d326499f4583f76dff423763d2
ambil vo-aacenc_0.1.3.orig.tar.gz v/vo-aacenc e51a7477a359f18df7c4f82d195dab4e14e7414cbd48cf79cc195fc446850f36
tar xf "$K/openh264_2.4.1+dfsg.orig.tar.xz" -C "$K/h264" --strip-components=1
tar xf "$K/vo-aacenc_0.1.3.orig.tar.gz" -C "$K/aac" --strip-components=1
H="$K/h264/codec"; A="$K/aac"
P="$H/processing/src"
INC="-I$H/api/wels -I$H/common/inc -I$H/encoder/core/inc -I$H/encoder/plus/inc -I$H/processing/interface -I$P/common -I$P/adaptivequantization -I$P/downsample -I$P/scrolldetection -I$P/vaacalc"
IAC="-I$A/aacenc/inc -I$A/aacenc/basic_op -I$A/common/include"      # terpisah: openh264 juga punya typedefs.h
rakit(){      # rakit <sdk> <sasaran> <hasil>
	local o="$K/obj-$3" c neon=""; mkdir -p "$o"; case $2 in arm64*) neon=-DHAVE_NEON_AARCH64;; esac
	c="$(xcrun --sdk "$1" --find clang) -isysroot $(xcrun --sdk "$1" --show-sdk-path) -target $2 -O3 -fvisibility=hidden -DNDEBUG $neon"
	{
		find "$H/common/src" "$H/encoder/core/src" "$H/encoder/plus/src" "$P" -name '*.cpp' | grep -v 'DllEntry.cpp\|common/src/utils_' | while read -r f; do echo "$c -std=c++11 $INC -w -c $f -o $o/$(echo "${f#"$H"/}" | tr / _).o"; done
		for f in "$A"/common/cmnMemory.c "$A"/aacenc/basic_op/*.c "$A"/aacenc/src/*.c; do echo "$c $IAC -w -c $f -o $o/aac_$(basename "$f").o"; done
		[ -z "$neon" ] || for f in "$H"/common/arm64/*.S "$H"/encoder/core/arm64/*.S "$P"/arm64/*.S; do case $f in *common_macro.S) ;; *) echo "$c -I$H/common/arm64 -c $f -o $o/$(echo "${f#"$H"/}" | tr / _).o";; esac; done
		echo "$c -std=c++17 $INC $IAC -I$SINI -Wall -Wno-parentheses -c $SINI/video.cpp -o $o/video.o"
	} > "$K/perintah-$3"
	split -l 40 "$K/perintah-$3" "$K/bagian-$3-"; for b in "$K/bagian-$3-"*; do bash -e "$b" & done; for p in $(jobs -p); do wait "$p"; done
	xcrun --sdk "$1" libtool -static -no_warning_for_no_symbols -o "$K/$3.a" "$o"/*.o
}
mkdir -p "$K/iphoneos" "$K/iphonesimulator"
rakit iphoneos arm64-apple-ios14.0 hp
rakit iphonesimulator arm64-apple-ios14.0-simulator tiruan-arm
rakit iphonesimulator x86_64-apple-ios14.0-simulator tiruan-intel
cp "$K/hp.a" "$K/iphoneos/libperekam.a"
lipo -create "$K/tiruan-arm.a" "$K/tiruan-intel.a" -output "$K/iphonesimulator/libperekam.a"
rm -rf "$TUJUAN"
xcodebuild -create-xcframework -library "$K/iphoneos/libperekam.a" -library "$K/iphonesimulator/libperekam.a" -output "$TUJUAN"
nm -gU "$K/iphoneos/libperekam.a" 2> /dev/null | grep perekam_video_mulai; du -sh "$TUJUAN"
