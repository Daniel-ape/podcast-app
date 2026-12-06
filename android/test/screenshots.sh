#!/usr/bin/env bash
# Installerar appen i en Android-emulator, klickar runt och tar skärmbilder.
set -x
mkdir -p shots
PKG=com.danielape.wave

# Emulatorn visar ibland "Pixel Launcher isn't responding" – tryck bort den
dismiss_anr() {
  adb shell uiautomator dump /sdcard/anr.xml >/dev/null 2>&1
  adb pull /sdcard/anr.xml anr.xml >/dev/null 2>&1
  pos=$(python3 - <<'PY'
import re, xml.etree.ElementTree as ET
try:
    nodes = list(ET.parse('anr.xml').iter('node'))
except Exception:
    nodes = []
if any("isn't responding" in (n.get('text') or '') for n in nodes):
    for n in nodes:
        if (n.get('text') or '') in ('Wait', 'Vänta'):
            x1, y1, x2, y2 = map(int, re.findall(r'\d+', n.get('bounds')))
            print((x1 + x2) // 2, (y1 + y2) // 2)
            break
PY
)
  if [ -n "$pos" ]; then adb shell input tap $pos; echo "stängde ANR-ruta"; sleep 2; fi
}

shot() { sleep "${2:-2}"; dismiss_anr; adb exec-out screencap -p > "shots/$1.png"; }

# Trycker på ett element som har en viss text eller beskrivning (sista träffen om $2=last)
tap() {
  dismiss_anr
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

# Skriver text i fältet som har fokus
type_text() {
  esc=$(python3 -c 'import sys,shlex; t=sys.argv[1].replace(" ","%s"); print("".join("\\"+c if c in "()<>|;&*~\"'"'"'$`\\" else c for c in t))' "$1")
  adb shell input text "$esc"
  sleep 1
}

# Låt emulatorn starta klart och stäng av hemskärmsappen som ofta hänger sig
sleep 20
adb shell pm disable-user --user 0 com.google.android.apps.nexuslauncher || true
adb shell settings put global hide_error_dialogs 1 || true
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

# --- Podd- och avsnittssidor ---
adb shell input keyevent KEYCODE_BACK; sleep 2
tap "Bibliotek" last
tap "Hänt På Restaurang"
shot 11-podd 6
tap "Ospelade"
shot 12-podd-ospelade 2
tap "Alla"
adb shell input swipe 540 1900 540 900 300; sleep 2
tap "HPR"
shot 13-avsnitt 3
tap "Kö"
shot 14-lagt-i-ko 2
tap "Ladda ner"
shot 15-laddar-ner 8
adb shell input keyevent KEYCODE_BACK; sleep 2
adb shell input keyevent KEYCODE_BACK; sleep 2
tap "Kö" 
shot 16-ko 2

# --- Spelarens menyer ---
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
sleep 3
tap "Hastighet"
shot 17-hastighet 2
tap "1,5×"
tap "Sovtimer"
shot 18-sovtimer 2
tap "15 minuter"
shot 19-spelare-timer 2
adb shell input keyevent KEYCODE_BACK; sleep 2

# --- Admin-inloggning ---
tap "Hem" last
adb shell input tap 990 150; sleep 3
tap "Logga in som admin"
shot 20-admin-login 2
tap "E-post"
type_text "fel@exempel.se"
tap "Lösenord"
type_text "fellosenord123"
adb shell input keyevent KEYCODE_BACK; sleep 1
tap "Logga in" last
shot 21-admin-fel-losenord 6
if [ -n "$ADMIN_EMAIL" ] && [ -n "$ADMIN_PASSWORD" ]; then
  adb shell input keyevent KEYCODE_BACK; sleep 2
  tap "Logga in som admin"
  tap "E-post"
  type_text "$ADMIN_EMAIL"
  tap "Lösenord"
  type_text "$ADMIN_PASSWORD"
  adb shell input keyevent KEYCODE_BACK; sleep 1
  tap "Logga in" last
  shot 22-admin-panel 8
  tap "Lägg till podd"
  shot 23-admin-lagg-till 2
  tap "Sök efter en podd"
  type_text "Sommar"
  shot 24-admin-sok 8
  echo "Admin-inloggning testad" >> shots/krasch-logg.txt
fi

adb logcat -d -b crash > shots/krasch-logg.txt || true
adb logcat -d AndroidRuntime:E '*:S' >> shots/krasch-logg.txt || true
adb shell pidof $PKG && echo "Appen kör fortfarande" >> shots/krasch-logg.txt
ls -la shots
