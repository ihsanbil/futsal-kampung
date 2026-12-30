#!/bin/bash
# bangun.sh linux|windows|android [folder kerja]: merakit pembuat video (video.cpp) ke assets/video/.
# Sumber openh264 (BSD) dan vo-aacenc (Apache 2.0) diambil dari arsip Ubuntu, dicek sidik jarinya.
# Android butuh NDK=/folder/android-ndk-r27d. Windows butuh g++-mingw-w64-x86-64-posix. Linux/Windows butuh nasm.
set -e
SINI=$(cd "$(dirname "$0")" && pwd); TUJUAN="$SINI/../assets/video"; U=$1; K=${2:-/tmp/futsal27-video}
mkdir -p "$K" "$TUJUAN"
ambil(){ [ -s "$K/$1" ] || curl -fsSL -o "$K/$1" "http://archive.ubuntu.com/ubuntu/pool/universe/$2/$1"; echo "$3  $K/$1" | sha256sum -c --quiet; }
ambil openh264_2.4.1+dfsg.orig.tar.xz o/openh264 4cd1276d73cf2807a886b0910771e1f202b957d326499f4583f76dff423763d2
ambil vo-aacenc_0.1.3.orig.tar.gz v/vo-aacenc e51a7477a359f18df7c4f82d195dab4e14e7414cbd48cf79cc195fc446850f36
[ -d "$K/h264" ] || { mkdir -p "$K/h264"; tar xf "$K/openh264_2.4.1+dfsg.orig.tar.xz" -C "$K/h264" --strip-components=1; }
[ -d "$K/aac" ] || { mkdir -p "$K/aac"; tar xf "$K/vo-aacenc_0.1.3.orig.tar.gz" -C "$K/aac" --strip-components=1; }
H="$K/h264/codec"; A="$K/aac"

rakit(){      # rakit nama hasil "CXX" "CC" "bendera" "bendera tautan" "asm x86 atau folder arm"
	local n=$1 hasil=$2 cxx=$3 cc=$4 b=$5 t=$6 s=$7 o="$K/obj-$1"
	mkdir -p "$o"
	local inc="-I$H/api/wels -I$H/common/inc -I$H/encoder/core/inc -I$H/encoder/plus/inc -I$H/processing/interface -I$H/processing/src/common -I$H/processing/src/adaptivequantization -I$H/processing/src/downsample -I$H/processing/src/scrolldetection -I$H/processing/src/vaacalc"
	local iac="-I$A/aacenc/inc -I$A/aacenc/basic_op -I$A/common/include"
	local umum="-O3 -fPIC -fvisibility=hidden -ffunction-sections -fdata-sections -DNDEBUG $b"
	{
		for f in $(ls $H/common/src/*.cpp $H/encoder/core/src/*.cpp $H/encoder/plus/src/*.cpp; find $H/processing/src -name '*.cpp'); do
			case $f in *DllEntry.cpp|*common/src/utils_*) continue;; esac
			echo "$cxx -std=c++11 $umum $inc -w -c $f -o $o/$(echo ${f#$H/} | tr / _).o"
		done
		for f in $A/common/cmnMemory.c $A/aacenc/basic_op/*.c $A/aacenc/src/*.c; do echo "$cc $umum $iac -w -c $f -o $o/aac_$(basename $f).o"; done
		if [ "${s:0:4}" = nasm ]; then
			for f in $H/common/x86/*.asm $H/encoder/core/x86/*.asm $H/processing/src/x86/*.asm; do
				case $f in *asm_inc.asm) continue;; esac
				echo "$s -DHAVE_AVX2 -I$H/common/x86/ -o $o/$(echo ${f#$H/} | tr / _).o $f"
			done
		else
			for f in $H/common/$s/*.S $H/encoder/core/$s/*.S $H/processing/src/$s/*.S; do
				case $f in *common_macro.S) continue;; esac
				echo "$cc $umum -I$H/common/$s -c $f -o $o/$(echo ${f#$H/} | tr / _).o"
			done
		fi
		echo "$cxx -std=c++17 $umum $inc $iac -I$SINI -Wall -Wno-parentheses -c $SINI/video.cpp -o $o/video.o"
	} | xargs -P "$(nproc)" -I{} sh -c '{}'
	$cxx -shared -Wl,--gc-sections $o/*.o -o "$TUJUAN/$hasil" $t
	ls -la "$TUJUAN/$hasil"
}

case $U in
	linux) rakit linux perekam.linux.x86_64.so g++ gcc "-DX86_ASM -DHAVE_AVX2" "-static-libstdc++ -static-libgcc -lpthread -s" "nasm -f elf64 -DUNIX64";;
	windows) rakit windows perekam.windows.x86_64.dll x86_64-w64-mingw32-g++-posix x86_64-w64-mingw32-gcc-posix "-DX86_ASM -DHAVE_AVX2" "-static -s" "nasm -f win64 -DWIN64";;
	android)
		B="$NDK/toolchains/llvm/prebuilt/linux-x86_64/bin"; test -x "$B/clang"
		T="-static-libstdc++ -Wl,-z,max-page-size=16384 -Wl,--exclude-libs,ALL -s -llog"
		rakit android-arm64 libperekam.android.arm64.so "$B/aarch64-linux-android24-clang++" "$B/aarch64-linux-android24-clang" "-DHAVE_NEON_AARCH64" "$T" arm64
		rakit android-arm32 libperekam.android.arm32.so "$B/armv7a-linux-androideabi24-clang++" "$B/armv7a-linux-androideabi24-clang" "-DHAVE_NEON -mfpu=neon -marm" "$T" arm;;
	*) echo "bangun.sh linux|windows|android"; exit 1;;
esac
