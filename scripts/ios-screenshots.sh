#!/usr/bin/env bash
# Bygger appen för iPhone-simulatorn, öppnar varje skärm och tar en skärmbild.
set -x
mkdir -p shots-ios

brew install xcodegen >/dev/null
xcodegen generate
set -o pipefail
xcodebuild -project Wave.xcodeproj -target Wave -configuration Debug -sdk iphonesimulator \
  ARCHS=arm64 ONLY_ACTIVE_ARCH=NO SYMROOT="$PWD/build" CODE_SIGNING_ALLOWED=NO build 2>&1 \
  | grep -E "error:|BUILD" || true
APP=build/Debug-iphonesimulator/Athena.app
test -f "$APP/Athena" || { echo "Bygget misslyckades"; exit 1; }

# [ipad] i commit-meddelandet (preview): bilderna tas på en iPad och sparas som namn-ipad.png
IPAD=""
[ "${GITHUB_REF_NAME:-}" = "preview" ] && git log -1 --format=%B | grep -q '\[ipad\]' && IPAD=1
# Välj en iPhone-simulator (helst en Pro-modell), eller en iPad
UDID=$(xcrun simctl list devices available -j | IPAD="$IPAD" python3 -c '
import json, sys, os
ipad = os.environ.get("IPAD") == "1"
devs = [d for rt, ds in json.load(sys.stdin)["devices"].items() if "iOS" in rt for d in ds if d["name"].startswith("iPad" if ipad else "iPhone")]
if ipad:
    pick = next((d for d in reversed(devs) if "Pro" in d["name"] and "13" in d["name"]), next((d for d in reversed(devs) if "Pro" in d["name"]), devs[-1] if devs else None))
else:
    pick = next((d for d in reversed(devs) if "Pro" in d["name"] and "Max" not in d["name"]), devs[-1] if devs else None)
print(pick["udid"] if pick else "")')
echo "Simulator: $UDID"
xcrun simctl boot "$UDID" || true
xcrun simctl bootstatus "$UDID" -b
xcrun simctl ui "$UDID" appearance dark || true
xcrun simctl status_bar "$UDID" override --time "9:41" --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3 || true
xcrun simctl install "$UDID" "$APP"
BUNDLE=$(/usr/libexec/PlistBuddy -c "Print CFBundleIdentifier" "$APP/Info.plist")

# Står det t.ex. [bilder: player playerbook] i commit-meddelandet tas bara de bilderna
ONLY=""
[ "${GITHUB_REF_NAME:-}" = "preview" ] && ONLY=$(git log -1 --format=%B | sed -n 's/.*\[bilder: *\([^]]*\)\].*/\1/p' | tail -1)
echo "Bara: ${ONLY:-alla}"
# [språk: en] i commit-meddelandet tar bilderna på engelska och sparar dem som namn-en.png
SHOTLANG=""
[ "${GITHUB_REF_NAME:-}" = "preview" ] && SHOTLANG=$(git log -1 --format=%B | sed -n 's/.*\[språk: *\([a-z][a-z]\)\].*/\1/p' | tail -1)
SUFFIX=""; LANGARGS=""
if [ -n "$SHOTLANG" ]; then SUFFIX="-$SHOTLANG"; LANGARGS="-lang $SHOTLANG"; fi
if [ -n "$IPAD" ]; then SUFFIX="$SUFFIX-ipad"; fi

shot() {
  if [ -n "$ONLY" ] && ! printf ' %s ' "$ONLY" | grep -q " $1 "; then return; fi
  xcrun simctl terminate "$UDID" "$BUNDLE" 2>/dev/null || true
  xcrun simctl launch "$UDID" "$BUNDLE" -shot "$1" $LANGARGS
  # iPad-simulatorn är långsammare: dubbelt så lång väntan
  if [ "${IPAD:-}" = "1" ]; then sleep $(( $2 * 2 )); else sleep "$2"; fi
  xcrun simctl io "$UDID" screenshot "shots-ios/$1$SUFFIX.png"
  D=$(xcrun simctl get_app_container "$UDID" "$BUNDLE" data 2>/dev/null)
  if [ -n "$D" ] && [ -f "$D/Documents/shotlog.txt" ]; then echo "--- shotlog $1"; cat "$D/Documents/shotlog.txt"; rm -f "$D/Documents/shotlog.txt"; fi
}

# Med bara några bilder: starta appen en stund först så katalogen och flödena hinner laddas
if [ -n "$ONLY" ]; then
  xcrun simctl launch "$UDID" "$BUNDLE" -shot homeempty $LANGARGS
  sleep 40
fi

shot splash 3
shot onboarding0 12
shot onboarding1 5
shot homeempty 15
shot libraryempty 10
shot home 25
shot explore 35
shot explore2 12
shot library 15
shot books 12
shot podcast 25
shot book 45
shot bookscrolled 30
shot podcastsearch 30
shot showall 25
shot queue 15
shot playing 25
shot player 45
shot player_apple 45
shot player_spotify 45
shot player_cover 45
shot playertheme_christmas 45
shot playertheme_aurora 45
shot playertheme_newyear 45
shot playertheme_goldenhour 45
shot playerbook 70
shot playerspeed 25
shot playeroutput 50
shot topchart 35
shot discover 35
shot discoverbooks 35
shot pick_theme 12
shot pick_accent 12
shot pick_icon 12
shot pick_dock 12
shot pick_stats 45
shot look_athena_gold_ios26 30
shot look_oled_blue_spotify 30
shot look_athena_teal_compact 30
shot look_dynamic_gold_classic 30
shot look_oled_pink_ios26 30
shot look_christmas_gold_spotify 30
shot look_newyear_gold_compact 30
shot look_goldenhour_orange_ios26 30
shot look_aurora_teal_classic 30
shot settings 18
shot admin 15
shot adminselect 15
ls -la shots-ios

# Sist: byt till engelska medan appen är igång och visa Inställningar (byter språket i appen permanent)
shot settingsen 25

# Film av uppstarten (kallstart), bara när alla bilder tas
if [ -n "$ONLY" ]; then exit 0; fi
xcrun simctl terminate "$UDID" "$BUNDLE" 2>/dev/null || true
sleep 1
xcrun simctl io "$UDID" recordVideo --codec=h264 --force shots-ios/uppstart.mp4 &
REC=$!
sleep 2
xcrun simctl launch "$UDID" "$BUNDLE"
sleep 12
kill -INT $REC; wait $REC || true
