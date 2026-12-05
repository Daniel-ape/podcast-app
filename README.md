# Wave – podcast-app för iPhone

SwiftUI-app (iOS 17+). Byggs utan Mac via GitHub Actions till en osignerad `Wave.ipa` som du installerar med Sideloadly.

## Funktioner
- Utforska poddarna som admin lagt in, sök och filtrera på kategori
- Admin: logga in under Profil, lägg till poddar via sök i Apple Podcasts eller RSS-länk, ta bort poddar
- Prenumerationer, ”Nytt”-flöde med senaste avsnitten, ”Fortsätt lyssna”
- Uppspelning i bakgrunden, låsskärm/Control Center, AirPods-knappar
- −15 / +30 s, hastighet 0,8–2×, sovtimer (även ”när avsnittet tar slut”)
- Kö (spela härnäst / sist), sparar var du slutade i varje avsnitt
- Nedladdning för offline-lyssning
- Ljust och mörkt läge, flytande glas-dock

## Användare och admin
Bara admin kan lägga till och ta bort poddar. Användare ser poddarna under **Utforska** och kan följa, spara, köa och lyssna.
Poddlistan ligger i en Supabase-databas – se **ADMIN-SETUP.md** för hur du kopplar den och gör dig själv till admin.

## Webbversion (testa först)
Mappen `docs/` är en fristående webbapp med samma funktioner (utom nedladdning för offline).
1. Ladda upp repot till GitHub (se nedan).
2. Settings → Pages → Source: **Deploy from a branch**, Branch: **main**, mapp: **/docs** → Save.
3. Öppna `https://daniel-ape.github.io/Wave/` i Safari på iPhonen → Dela → **Lägg till på hemskärmen**.

RSS-flöden hämtas direkt när det går, annars via en offentlig CORS-proxy (corsproxy.io / allorigins). Det innebär att flödets adress passerar proxyn – undvik det för privata flöden med hemliga nycklar tills appen är byggd.

Du kan också testa på datorn genom att dubbelklicka på `docs/index.html`.

## Bygga IPA
1. Skapa ett nytt repo på GitHub (t.ex. `Daniel-ape/Wave`).
2. Ladda upp alla filer i den här mappen (inklusive den dolda mappen `.github`).
3. GitHub Actions startar automatiskt (fliken **Actions** → ”Build IPA”). Tar ca 5 min.
4. Ladda ner `Wave.ipa` från **Releases → latest**.
5. Installera med Sideloadly på din PC som vanligt.

Projektet genereras från `project.yml` med XcodeGen i molnet – ingen Xcode-fil behövs i repot.
