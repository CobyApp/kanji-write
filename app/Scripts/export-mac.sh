#!/bin/bash
# Archives the Mac app (Mac Catalyst) and exports a .pkg signed for the App Store.
#   Scripts/export-mac.sh <build number> <output dir> [xcodebuild authentication flags…]
#
# Xcode only signs an archive that has iCloud and app-group entitlements with a
# development profile, and that needs a registered Mac, which a CI runner is not.
# So the archive is built unsigned and given its entitlements with an ad-hoc
# signature; the export then replaces that with the distribution signature.
set -euo pipefail
cd "$(dirname "$0")/.."
BUILD=$1; OUT=$2; shift 2
TEAM=$(sed -nE 's/.*"DEVELOPMENT_TEAM": *"([^"]+)".*/\1/p' Project.swift | head -1)
ARCHIVE=$OUT/KanjiApp-mac.xcarchive
mkdir -p "$OUT"

xcodebuild archive -workspace KanjiWrite.xcworkspace -scheme KanjiApp -configuration Release \
  -destination "generic/platform=macOS,variant=Mac Catalyst" -archivePath "$ARCHIVE" \
  CURRENT_PROJECT_VERSION="$BUILD" CODE_SIGNING_ALLOWED=NO -quiet ${DERIVED_DATA:+-derivedDataPath "$DERIVED_DATA"}

APP=$ARCHIVE/Products/Applications/KanjiApp.app
sign() { # bundle, entitlements file, bundle id
  sed -e "s/\$(TeamIdentifierPrefix)/$TEAM./" -e "s/\$(CFBundleIdentifier)/$3/" "$2" > "$OUT/entitlements.plist"
  codesign --force --sign - --options runtime --entitlements "$OUT/entitlements.plist" "$1"
}
bundle_id() { /usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$1/Contents/Info.plist"; }
WIDGET=$APP/Contents/PlugIns/KanjiWidget.appex
sign "$WIDGET" Sources/KanjiWidget/KanjiWidgetMac.entitlements "$(bundle_id "$WIDGET")"
sign "$APP" Sources/KanjiApp/KanjiAppMac.entitlements "$(bundle_id "$APP")"

cat > "$OUT/export.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>method</key><string>app-store-connect</string>
<key>destination</key><string>export</string>
<key>signingStyle</key><string>automatic</string>
<key>teamID</key><string>$TEAM</string>
<key>manageAppVersionAndBuildNumber</key><false/>
</dict></plist>
PLIST
xcodebuild -exportArchive -archivePath "$ARCHIVE" -exportPath "$OUT/mac" \
  -exportOptionsPlist "$OUT/export.plist" -allowProvisioningUpdates "$@"

# A build without these would lose iCloud sync or be refused, so check the result.
PKG=$(ls "$OUT"/mac/*.pkg)
rm -rf "$OUT/check"; pkgutil --expand-full "$PKG" "$OUT/check"
SIGNED=$(find "$OUT/check" -name KanjiApp.app -maxdepth 4 | head -1)
codesign --verify --deep --strict "$SIGNED"
RIGHTS=$(codesign -d --entitlements - --xml "$SIGNED" 2>/dev/null)
for right in com.apple.security.app-sandbox group.com.cobyapp.kanjiwrite "$TEAM.com.cobyapp.kanjiwrite"; do
  grep -qF "$right" <<<"$RIGHTS" || { echo "error: the Mac app is missing $right"; exit 1; }
done
codesign -dvv "$SIGNED" 2>&1 | grep -E "Authority|TeamIdentifier"
