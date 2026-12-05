#!/usr/bin/env bash
# Installerar appen i en Android-emulator, klickar runt och tar skärmbilder.
set -x
mkdir -p shots
PKG=com.danielape.wave

shot() { sleep "${2:-2}"; adb exec-out screencap -p > "shots/$1.png"; }

# Trycker på ett element som har en viss text eller beskrivning (sista träffen om $2=last)
tap() {
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb pull /sdcard/ui.xml ui.xml >/dev/null 2>&1
  pos=$(python3 - "$1" "${2:-first}" <<'PY'
import re, sys, xml.etree.ElementTree as ET
want, which = sys.argv[1], sys.argv[2]
hits = []
for n in ET.parse('ui.xml').iter('node'):
    if want in (n.get('text') or '') or want == (n.get('content-desc') or ''):
        x1, y1, x2, y2 = map(int, re.findall(r'\d+', n.get('bounds')))
        hits.append(((x1 + x2) // 2, (y1 + y2) // 2))
if hits:
    x, y = hits[-1] if which == 'last' else hits[0]
    print(x, y)
PY
)
  if [ -n "$pos" ]; then adb shell input tap $pos; echo "tap '$1' -> $pos"; else echo "HITTADE INTE '$1'"; fi
  sleep 2
}

adb install -r Wave.apk
adb shell pm grant $PKG android.permission.POST_NOTIFICATIONS || true
adb logcat -c
adb shell am start -n $PKG/.ui.MainActivity
shot 01-valkommen 10
tap "Kom igång"
shot 02-namn
tap "Hoppa över"
shot 03-hem-tom 3
tap "Utforska" last
shot 04-utforska 8
tap "Följ"
shot 05-foljer 2
tap "Hem" last
shot 06-hem 12
tap "Spela"
shot 07-spelar 8
tap "Bibliotek" last
shot 08-bibliotek 3
# Öppna spelaren genom att trycka på miniaspelaren (raden med paus-knappen längst ner)
adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
adb pull /sdcard/ui.xml ui.xml >/dev/null 2>&1
pos=$(python3 - <<'PY'
import re, xml.etree.ElementTree as ET
best = None
for n in ET.parse('ui.xml').iter('node'):
    if (n.get('content-desc') or '') in ('Pausa', 'Spela'):
        x1, y1, x2, y2 = map(int, re.findall(r'\d+', n.get('bounds')))
        if best is None or y1 > best[1]:
            best = ((x1 + x2) // 2, y1, (y1 + y2) // 2)
if best:
    print(300, best[2])
PY
)
[ -n "$pos" ] && adb shell input tap $pos
shot 09-spelaren 4
adb shell input keyevent KEYCODE_BACK
sleep 2
tap "Hem" last
adb shell input tap 990 150
shot 10-installningar 3

adb logcat -d -b crash > shots/krasch-logg.txt || true
adb logcat -d AndroidRuntime:E '*:S' >> shots/krasch-logg.txt || true
adb shell pidof $PKG && echo "Appen kör fortfarande" >> shots/krasch-logg.txt
ls -la shots
