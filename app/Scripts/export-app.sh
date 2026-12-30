#!/bin/bash
# Archives the app and exports it signed for the App Store.
#   Scripts/export-app.sh <ios|mac> <build number> <output dir> [xcodebuild authentication flags…]
# Leaves the .ipa or .pkg in <output dir>/<ios|mac>.
#
# Letting Xcode sign the archive costs a new development certificate on every CI
# run until the account has no room for more, and on the Mac also a registered
# device. So the archive is built unsigned and given its entitlements with an
# ad-hoc signature; the export then puts the distribution signature in place.
set -euo pipefail
cd "$(dirname "$0")/.."
PLATFORM=$1; BUILD=$2; OUT=$3; shift 3
case $PLATFORM in
  ios) DESTINATION="generic/platform=iOS" ;;
  mac) DESTINATION="generic/platform=macOS,variant=Mac Catalyst" ;;
  *) echo "error: platform must be ios or mac"; exit 1 ;;
esac
TEAM=$(sed -nE 's/.*"DEVELOPMENT_TEAM": *"([^"]+)".*/\1/p' Project.swift | head -1)
ARCHIVE=$OUT/KanjiApp-$PLATFORM.xcarchive
mkdir -p "$OUT"

xcodebuild archive -workspace KanjiWrite.xcworkspace -scheme KanjiApp -configuration Release \
  -destination "$DESTINATION" -archivePath "$ARCHIVE" \
  CURRENT_PROJECT_VERSION="$BUILD" CODE_SIGNING_ALLOWED=NO -quiet ${DERIVED_DATA:+-derivedDataPath "$DERIVED_DATA"}

APP=$ARCHIVE/Products/Applications/KanjiApp.app
# Xcode 26.6 names Catalyst bundles maccatalyst.<bundle id> whatever the build
# settings say, and App Store Connect knows no such app. Nothing is signed yet, so
# put the real names back.
if [ "$PLATFORM" = mac ]; then
  find "$APP" -name Info.plist | while read -r plist; do
    id=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$plist" 2>/dev/null) || continue
    /usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier ${id#maccatalyst.}" "$plist"
  done
  /usr/libexec/PlistBuddy -c "Set :ApplicationProperties:CFBundleIdentifier com.cobyapp.kanjiwrite" "$ARCHIVE/Info.plist"
fi
sign() { # bundle, entitlements file
  local info=$1/Info.plist id
  [ -f "$info" ] || info=$1/Contents/Info.plist
  id=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$info")
  sed -e "s/\$(TeamIdentifierPrefix)/$TEAM./" -e "s/\$(CFBundleIdentifier)/$id/" "$2" > "$OUT/entitlements.plist"
  codesign --force --sign - --generate-entitlement-der --entitlements "$OUT/entitlements.plist" "$1"
}
# Inside out: a signature covers what the bundle contains.
if [ "$PLATFORM" = mac ]; then
  sign "$APP/Contents/PlugIns/KanjiWidget.appex" Sources/KanjiWidget/KanjiWidgetMac.entitlements
  sign "$APP" Sources/KanjiApp/KanjiAppMac.entitlements
else
  sign "$APP/Watch/KanjiWatch.app/PlugIns/KanjiWatchWidget.appex" Sources/KanjiWatchWidget/KanjiWatchWidget.entitlements
  sign "$APP/Watch/KanjiWatch.app" Sources/KanjiWatch/KanjiWatch.entitlements
  sign "$APP/PlugIns/KanjiWidget.appex" Sources/KanjiWidget/KanjiWidget.entitlements
  sign "$APP" Sources/KanjiApp/KanjiApp.entitlements
fi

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
xcodebuild -exportArchive -archivePath "$ARCHIVE" -exportPath "$OUT/$PLATFORM" \
  -exportOptionsPlist "$OUT/export.plist" -allowProvisioningUpdates "$@"

# A build without its rights would lose iCloud sync, or its widgets their data,
# so check what was signed.
CHECK=$(mktemp -d)
if [ "$PLATFORM" = mac ]; then
  pkgutil --expand-full "$OUT"/mac/*.pkg "$CHECK/app"
else
  unzip -q "$OUT"/ios/*.ipa -d "$CHECK/app"
fi
SIGNED=$(find "$CHECK/app" -maxdepth 4 -name KanjiApp.app | head -1)
codesign --verify --deep --strict "$SIGNED"
ID=$(codesign -dvv "$SIGNED" 2>&1 | sed -n 's/^Identifier=//p')
[ "$ID" = com.cobyapp.kanjiwrite ] || { echo "error: the app is signed as $ID"; exit 1; }
need() { # bundle, right…
  local bundle=$1 rights right; shift
  rights=$(codesign -d --entitlements - --xml "$bundle" 2>/dev/null)
  for right in "$@"; do
    grep -qF "$right" <<<"$rights" || { echo "error: $(basename "$bundle") is missing $right"; exit 1; }
  done
}
GROUP=group.com.cobyapp.kanjiwrite
if [ "$PLATFORM" = mac ]; then
  need "$SIGNED" com.apple.security.app-sandbox $GROUP ubiquity-kvstore-identifier "$TEAM.com.cobyapp.kanjiwrite"
  need "$SIGNED/Contents/PlugIns/KanjiWidget.appex" com.apple.security.app-sandbox $GROUP
else
  need "$SIGNED" $GROUP ubiquity-kvstore-identifier "$TEAM.com.cobyapp.kanjiwrite"
  need "$SIGNED/PlugIns/KanjiWidget.appex" $GROUP
  need "$SIGNED/Watch/KanjiWatch.app" $GROUP
  need "$SIGNED/Watch/KanjiWatch.app/PlugIns/KanjiWatchWidget.appex" $GROUP
fi
codesign -dvv "$SIGNED" 2>&1 | grep -E "Authority|TeamIdentifier"
rm -rf "$CHECK"
