#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PROJECT="$ROOT/KietNgoc.xcodeproj"
ARCHIVE="$ROOT/build/KietNgoc.xcarchive"
EXPORT_DIR="$ROOT/build/ipa"

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "ERROR: Native iOS archive/export requires macOS with Xcode."
  exit 2
fi
if ! command -v xcodebuild >/dev/null 2>&1; then
  echo "ERROR: Xcode command-line tools are not installed."
  exit 2
fi
if [[ -z "${TEAM_ID:-}" ]]; then
  echo "Set your Apple Developer Team ID first:"
  echo "  TEAM_ID=YOUR_TEAM_ID ./Scripts/build_ipa.sh"
  exit 2
fi

"$ROOT/Scripts/prepare_assets.sh"
mkdir -p "$ROOT/build"

xcodebuild \
  -project "$PROJECT" \
  -scheme KietNgoc \
  -configuration Release \
  -destination 'generic/platform=iOS' \
  -archivePath "$ARCHIVE" \
  -derivedDataPath "$ROOT/build/DerivedData" \
  -allowProvisioningUpdates \
  DEVELOPMENT_TEAM="$TEAM_ID" \
  CODE_SIGN_STYLE=Automatic \
  archive

cat > "$ROOT/build/ExportOptions.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>method</key><string>development</string>
  <key>teamID</key><string>$TEAM_ID</string>
  <key>signingStyle</key><string>automatic</string>
  <key>compileBitcode</key><false/>
  <key>stripSwiftSymbols</key><true/>
</dict></plist>
PLIST

mkdir -p "$EXPORT_DIR"
xcodebuild -exportArchive \
  -archivePath "$ARCHIVE" \
  -exportPath "$EXPORT_DIR" \
  -exportOptionsPlist "$ROOT/build/ExportOptions.plist" \
  -allowProvisioningUpdates

IPA="$(find "$EXPORT_DIR" -maxdepth 1 -name '*.ipa' -type f -print -quit)"
if [[ -z "$IPA" || ! -s "$IPA" ]]; then
  echo "ERROR: Xcode did not produce an IPA. Check signing/provisioning errors above."
  exit 1
fi

echo "IPA exported: $IPA"
