#!/bin/sh
# Resources/dmg/background.html을 이 Mac의 Chrome으로 1배·2배로 찍어 Resources/dmg-background.tiff(두 해상도)로 만든다.
set -e
cd "$(dirname "$0")/.."
CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
[ -x "$CHROME" ] || { echo "Google Chrome이 필요해요"; exit 1; }
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
for s in 1 2; do
  "$CHROME" --headless=new --disable-gpu --hide-scrollbars --force-device-scale-factor=$s --window-size=660,400 \
    --screenshot="$TMP/bg@$s.png" "file://$PWD/Resources/dmg/background.html" >/dev/null 2>&1
done
# 2배 이미지는 144dpi로 적어야 Finder가 Retina용으로 고른다
sips -s dpiWidth 144 -s dpiHeight 144 "$TMP/bg@2.png" >/dev/null
tiffutil -cat "$TMP/bg@1.png" "$TMP/bg@2.png" -out "$TMP/bg.tiff" >/dev/null
tiffutil -lzw "$TMP/bg.tiff" -out Resources/dmg-background.tiff >/dev/null
echo "만듦: Resources/dmg-background.tiff"
