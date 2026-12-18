#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PHOTO="$ROOT/KietNgoc/Assets.xcassets/CouplePhoto.imageset/couple-photo.jpg"
ICON_SET="$ROOT/KietNgoc/Assets.xcassets/AppIcon.appiconset"
TMP="$(mktemp -t kiet-ngoc-square).png"
trap 'rm -f "$TMP"' EXIT

if [ ! -f "$PHOTO" ]; then
  echo "Missing bundled photo: $PHOTO" >&2
  exit 1
fi

WIDTH="$(sips -g pixelWidth "$PHOTO" | awk '/pixelWidth/ {print $2}')"
HEIGHT="$(sips -g pixelHeight "$PHOTO" | awk '/pixelHeight/ {print $2}')"
SIDE="$WIDTH"
if [ "$HEIGHT" -lt "$WIDTH" ]; then SIDE="$HEIGHT"; fi
# Center crop to a square for icons. The original portrait remains unchanged for Launch Screen.
sips -c "$SIDE" "$SIDE" "$PHOTO" --out "$TMP" >/dev/null
make_icon() { sips -s format png -z "$1" "$1" "$TMP" --out "$ICON_SET/$2" >/dev/null; }
make_icon 40 AppIcon-40-0.png
make_icon 60 AppIcon-60-1.png
make_icon 58 AppIcon-58-2.png
make_icon 87 AppIcon-87-3.png
make_icon 80 AppIcon-80-4.png
make_icon 120 AppIcon-120-5.png
make_icon 120 AppIcon-120-6.png
make_icon 180 AppIcon-180-7.png
make_icon 1024 AppIcon-1024.png
echo "App Icon regenerated from the bundled original photo."
