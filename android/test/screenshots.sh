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

# Trycker på första texten under en rubrik (t.ex. första podden under "Poddar i Athena").
# Sparar texten i $TAPPED så samma sak kan öppnas igen senare.
tap_below() {
  dismiss_anr
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb pull /sdcard/ui.xml ui.xml >/dev/null 2>&1
  out=$(python3 - "$1" <<'PY'
import re, sys, xml.etree.ElementTree as ET
anchor = sys.argv[1]
nodes = []
for n in ET.parse('ui.xml').iter('node'):
    x1, y1, x2, y2 = map(int, re.findall(r'\d+', n.get('bounds')))
    nodes.append((n.get('text') or '', x1, y1, x2, y2))
top = None
for t, x1, y1, x2, y2 in nodes:
    if t and re.search(anchor, t):
        top = y2; break
if top is not None:
    for t, x1, y1, x2, y2 in nodes:
        if len(t.strip()) > 3 and y1 >= top and x1 < 700 and y2 - y1 < 200:
            print((x1 + x2) // 2, (y1 + y2) // 2, t.replace('\n', ' ')[:60]); break
PY
)
  if [ -n "$out" ]; then
    set -- $out; adb shell input tap $1 $2; TAP_POS="$1 $2"; shift 2; TAPPED="$*"; echo "tap under -> $TAPPED"
  else echo "HITTADE INTE NÅGOT UNDER '$1'"; fi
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
sleep 1.2; adb exec-out screencap -p > shots/00-uppstart.png
shot 01-valkommen 8
tap "Fortsätt utan konto"
shot 02-namn
tap "Börja lyssna" last
shot 03-hem-tom 3
adb logcat -d -b crash > shots/krasch-tidig.txt || true
[ -s shots/krasch-tidig.txt ] || rm -f shots/krasch-tidig.txt
tap "Podcast" last
shot 04-utforska 8
adb shell input swipe 540 1900 540 700 400; sleep 2
shot 04b-kategorier 2
adb shell input swipe 540 700 540 1900 400; sleep 1
adb shell input swipe 540 700 540 1900 400; sleep 2
# Öppna första podden i topplistan (katalogen ändras, så inget fast namn)
tap_below "Poddar i Athena"
POD="$TAPPED"
shot 05-podd 8
tap "Följ"
shot 06-foljer 2
adb shell input keyevent KEYCODE_BACK; sleep 2
tap "Hem" last
shot 07-hem 12
tap "Spela"
shot 08-spelar 8
tap "Ljudböcker" last
shot 09b-ljudbocker 4
tap "Bibliotek" last
shot 09-bibliotek 3
# Öppna spelaren via miniaspelaren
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
shot 10-spelaren 4
tap "Hastighet"
shot 11-hastighet 2
tap "1,5×"
tap "Sovtimer"
shot 12-sovtimer 2
tap "15 min"
shot 13-spelare-timer 2
adb shell input keyevent KEYCODE_BACK; sleep 2
tap "Kö"
shot 14-ko 2
adb shell input keyevent KEYCODE_BACK; sleep 2
tap "$POD"
shot 15-podd 6
tap "Ospelade"
shot 16-podd-ospelade 2
tap "Ospelade"
tap_below "Ospelade"
shot 17-avsnitt 3
tap "Fler val" last
shot 18-meny 2
tap "Lägg sist i kön"
adb shell input keyevent KEYCODE_BACK; sleep 2
adb shell input keyevent KEYCODE_BACK; sleep 2

# --- Video: kallstart och navigering ---
# Först en "torrkörning" som tar reda på var knapparna sitter, sedan spelas allt in utan
# uiautomator-dumpar emellan (de gör emulatorn seg och videon hackig).
pos_of() {
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb pull /sdcard/ui.xml ui.xml >/dev/null 2>&1
  python3 - "$1" "${2:-first}" <<'PY'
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
}
tap "Hem" last; sleep 3
T_HOME=$(pos_of "Hem" last); T_POD=$(pos_of "Podcast" last); T_BOOK=$(pos_of "Ljudböcker" last); T_LIB=$(pos_of "Bibliotek" last)
adb shell input tap $T_POD; sleep 3
tap_below "Poddar i Athena"; sleep 4
P_FIRST="$TAP_POS"
E_FIRST=$(adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; adb pull /sdcard/ui.xml ui.xml >/dev/null 2>&1; python3 - <<'PY'
import re, xml.etree.ElementTree as ET
nodes = []
for n in ET.parse('ui.xml').iter('node'):
    x1, y1, x2, y2 = map(int, re.findall(r'\d+', n.get('bounds')))
    nodes.append((n.get('text') or '', x1, y1, x2, y2))
top = next((y2 for t, x1, y1, x2, y2 in nodes if t == 'Ospelade'), None)
if top:
    for t, x1, y1, x2, y2 in nodes:
        if len(t.strip()) > 3 and y1 >= top and x1 < 700 and y2 - y1 < 200:
            print((x1 + x2) // 2, (y1 + y2) // 2); break
PY
)
echo "Video-positioner: hem=$T_HOME podd=$T_POD bok=$T_BOOK bib=$T_LIB forsta=$P_FIRST avsnitt=$E_FIRST"
adb shell input keyevent KEYCODE_BACK; sleep 2
adb shell input tap $T_HOME; sleep 2
adb shell am force-stop $PKG; sleep 2
adb shell screenrecord --bit-rate 8000000 --time-limit 50 /sdcard/navigering.mp4 &
sleep 2
adb shell am start -n $PKG/.ui.MainActivity
sleep 11
adb shell input tap $T_POD; sleep 2.5
[ -n "$P_FIRST" ] && adb shell input tap $P_FIRST; sleep 3
[ -n "$E_FIRST" ] && adb shell input tap $E_FIRST; sleep 3.5
adb shell input keyevent KEYCODE_BACK; sleep 2.5
adb shell input keyevent KEYCODE_BACK; sleep 2.5
adb shell input tap $T_BOOK; sleep 2.5
adb shell input tap $T_LIB; sleep 2.5
adb shell input tap $T_HOME; sleep 3
adb shell pkill -INT screenrecord || true
sleep 3
adb pull /sdcard/navigering.mp4 shots/navigering.mp4 || true

# --- Profil och admin-inloggning ---
tap "Hem" last
adb shell input tap 985 150; sleep 3
shot 19-profil 2
adb shell input swipe 540 1900 540 700 300; sleep 2
shot 20-profil-ner 1
# Om appen: allt visas inne i appen
adb shell input swipe 540 1900 540 500 300; sleep 1
adb shell input swipe 540 1900 540 500 300; sleep 2
tap "Om Athena"
shot 20b-om-athena 2
adb shell input swipe 540 1900 540 600 300; sleep 2
shot 20c-om-athena-ner 1
adb shell input keyevent KEYCODE_BACK; sleep 2
tap "Integritetspolicy"
shot 20d-integritet 2
adb shell input keyevent KEYCODE_BACK; sleep 2
tap "Kontakt och support"
shot 20e-kontakt 2
adb shell input keyevent KEYCODE_BACK; sleep 2
adb shell input swipe 540 700 540 1900 300; sleep 1
adb shell input swipe 540 700 540 1900 300; sleep 1
adb shell input swipe 540 1500 540 1100 300; sleep 2
tap "Logga in som admin"
shot 21-admin-login 2
tap "E-post"
type_text "fel@exempel.se"
tap "Lösenord"
type_text "fellosenord123"
adb shell input keyevent KEYCODE_BACK; sleep 1
tap "Logga in" last
shot 22-admin-fel-losenord 6
if [ -n "$ADMIN_EMAIL" ] && [ -n "$ADMIN_PASSWORD" ]; then
  adb shell input keyevent KEYCODE_BACK; sleep 2
  tap "Logga in som admin"
  tap "E-post"
  type_text "$ADMIN_EMAIL"
  tap "Lösenord"
  type_text "$ADMIN_PASSWORD"
  adb shell input keyevent KEYCODE_BACK; sleep 1
  tap "Logga in" last
  shot 23-admin-panel 8
  tap "Lägg till podd"
  shot 24-admin-lagg-till 2
  tap "Sök efter en podd"
  type_text "Sommar"
  shot 25-admin-sok 8
  echo "Admin-inloggning testad" >> shots/krasch-logg.txt
fi

# --- Film av uppstarten (kallstart) ---
adb shell am force-stop $PKG; sleep 1
adb shell screenrecord --time-limit 12 /sdcard/uppstart.mp4 &
sleep 1.5
adb shell am start -n $PKG/.ui.MainActivity >/dev/null
sleep 12; wait || true
adb pull /sdcard/uppstart.mp4 shots/uppstart.mp4 || true

# --- Flikraden på olika sorters telefoner ---
adb shell am force-stop $PKG
adb shell am start -n $PKG/.ui.MainActivity >/dev/null; sleep 6
shot 30-dock-gester 2
adb shell cmd overlay enable-exclusive --category com.android.internal.systemui.navbar.threebutton || adb shell cmd overlay enable com.android.internal.systemui.navbar.threebutton || true
sleep 15; adb shell settings get secure navigation_mode > shots/navlage.txt || true
adb shell dumpsys window | grep -i "navigationBar\|InsetsSource.*navigation" | head -5 >> shots/navlage.txt || true
 adb shell am force-stop $PKG; adb shell am start -n $PKG/.ui.MainActivity >/dev/null; sleep 6
shot 31-dock-tre-knappar 2
adb shell wm size 720x1280; adb shell wm density 360
sleep 4; adb shell am force-stop $PKG; adb shell am start -n $PKG/.ui.MainActivity >/dev/null; sleep 6
shot 32-dock-liten-skarm 2
adb shell settings put system font_scale 1.3
sleep 3; adb shell am force-stop $PKG; adb shell am start -n $PKG/.ui.MainActivity >/dev/null; sleep 6
shot 33-dock-stor-text 2
adb shell wm size 1600x2560; adb shell wm density 320
sleep 4; adb shell am force-stop $PKG; adb shell am start -n $PKG/.ui.MainActivity >/dev/null; sleep 6
shot 34-dock-surfplatta 2
adb shell wm size reset; adb shell wm density reset; adb shell settings put system font_scale 1.0
adb shell cmd overlay disable com.android.internal.systemui.navbar.threebutton || true
adb shell cmd overlay enable com.android.internal.systemui.navbar.gestural || true
sleep 3

# --- Språk: byt till engelska och finska och ta bilder, byt sedan tillbaka ---
adb shell am force-stop $PKG; adb shell am start -n $PKG/.ui.MainActivity >/dev/null; sleep 8
adb shell input tap 985 150; sleep 3
adb shell input swipe 540 1800 540 900 300; sleep 2
tap "English"; sleep 2
shot 40-sprak-installningar-en 2
adb shell input keyevent KEYCODE_BACK; sleep 2
shot 41-sprak-hem-en 2
tap "Podcasts" last; sleep 2
shot 42-sprak-podcast-en 2
tap "Home" last; sleep 2
adb shell input tap 985 150; sleep 3
adb shell input swipe 540 1800 540 900 300; sleep 2
tap "Suomi"; sleep 2
adb shell input keyevent KEYCODE_BACK; sleep 2
shot 43-sprak-hem-fi 2
adb shell input tap 985 150; sleep 3
adb shell input swipe 540 1800 540 900 300; sleep 2
tap "Svenska"; sleep 2
adb shell input keyevent KEYCODE_BACK; sleep 2

# --- Test av RSS-flöden (olika sorters länkar) ---
adb shell am force-stop $PKG
adb logcat -c
adb shell am start -n $PKG/.ui.MainActivity --es feedtest "'https://feeds.simplecast.com/54nAGcIl|https://feeds.megaphone.fm/darknetdiaries|https://api.sr.se/api/rss/pod/3966|https://rss.acast.com/varvet|https://podcasts.apple.com/se/podcast/the-daily/id1200361736|https://lexfridman.com/feed/podcast/|https://feeds.npr.org/510289/podcast.xml|https://feeds.megaphone.fm/hubermanlab|feeds.simplecast.com/54nAGcIl|https://open.spotify.com/show/abc|https://example.com'"
for i in $(seq 1 60); do sleep 3; adb logcat -d -s FeedTest | grep -q KLART && break; done
adb logcat -d -s FeedTest:I > shots/rss-test.txt || true

adb logcat -d -b crash > shots/krasch-logg.txt || true
adb logcat -d AndroidRuntime:E '*:S' >> shots/krasch-logg.txt || true
adb shell pidof $PKG && echo "Appen kör fortfarande" >> shots/krasch-logg.txt
ls -la shots
