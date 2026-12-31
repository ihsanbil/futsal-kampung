#!/bin/bash
# pasang_rilis.sh <berkas.ipa> <versi>: menaruh berkas iPhone di rilis yang sudah ada, tanpa menyentuh APK dan versi PC-nya.
set -e
gh release view "v$2" --repo "$GITHUB_REPOSITORY" --json assets --jq '.assets[].name' | tee sebelum.txt
grep -q "futsal-27-$2.apk" sebelum.txt
gh release upload "v$2" "$1" --repo "$GITHUB_REPOSITORY" --clobber
gh release view "v$2" --repo "$GITHUB_REPOSITORY" --json assets --jq '.assets[]|"\(.name) \(.size)"'
