# buka.sh: menyiapkan proyek Xcode dari artifact ke folder proyek/ dan memilih skemanya. Dipanggil dengan `source`.
xcodebuild -version
mkdir -p proyek && { command -v zstd > /dev/null || brew install -q zstd; } && zstd -dc proyek.tar.zst | tar -C proyek -xf -
PROYEK=$(ls -d proyek/*.xcodeproj | head -n 1)
SKEMA=$(xcodebuild -list -json -project "$PROYEK" | python3 -c "import json,sys; print(json.load(sys.stdin)['project']['schemes'][0])")
bangun() {      # bangun <sdk> <tujuan> [setelan]
  xcodebuild -project "$PROYEK" -scheme "$SKEMA" -configuration Release -sdk "$1" -destination "$2" -derivedDataPath hasil "${@:3}" \
    CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" build > xcode.log 2>&1 \
    || { grep -E "error|Undefined|ld:" xcode.log | sort -u | head -n 40; tail -n 30 xcode.log; return 1; }
  APP=$(find hasil/Build/Products -maxdepth 2 -name "*.app" | head -n 1); echo "Aplikasi: $APP $(du -sh "$APP" | cut -f1)"
}
