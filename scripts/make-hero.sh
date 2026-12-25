#!/bin/sh
# README 대표 이미지를 docs/screens 캡처로 만든다 (이 Mac의 Chrome으로 2배 해상도).
#   ./scripts/make-hero.sh      한국어 → docs/images/hero.png
#   ./scripts/make-hero.sh en   영어   → docs/images/en/hero.png (docs/screens/en 캡처)
set -e
cd "$(dirname "$0")/.."
CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
[ -x "$CHROME" ] || { echo "Google Chrome이 필요해요"; exit 1; }
if [ "$1" = "en" ]; then SCREENS=en; OUT=docs/images/en/hero.png; else SCREENS=.; OUT=docs/images/hero.png; fi
mkdir -p "$(dirname "$OUT")"
"$CHROME" --headless=new --disable-gpu --hide-scrollbars --force-device-scale-factor=2 --window-size=1400,760 \
  --default-background-color=00000000 --allow-file-access-from-files --virtual-time-budget=2000 \
  --screenshot="$PWD/$OUT" "file://$PWD/docs/hero/hero.html?screens=$SCREENS" >/dev/null 2>&1
echo "만듦: $OUT ($(sips -g pixelWidth -g pixelHeight "$OUT" | awk '/pixel/{printf "%s ", $2}'))"
