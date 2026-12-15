#!/usr/bin/env bash
# Android TV: installerar appen i en tv-emulator och tar skärmbilder av tv-gränssnittet.
set -x
mkdir -p shots-tv
PKG=com.danielape.wave
adb install -r Wave.apk
adb shell pm grant $PKG android.permission.POST_NOTIFICATIONS 2>/dev/null || true

shot() {
  adb shell am force-stop $PKG
  adb shell am start -n $PKG/.ui.MainActivity --es tvshot "$1"
  sleep "$2"
  adb exec-out screencap -p > "shots-tv/tv-$1.png"
}

# Första starten: låt katalogen laddas
adb shell am start -n $PKG/.ui.MainActivity
sleep 40

shot home 30
shot podcast 35
shot book 40
shot player 50
shot search 25
shot chart 35
shot devices 50
# Uppstartsanimationen mitt i (ugglan öppnar ögonen)
adb shell am force-stop $PKG
adb shell am start -n $PKG/.ui.MainActivity
sleep 1.6
adb exec-out screencap -p > shots-tv/tv-splash.png
ls -la shots-tv
