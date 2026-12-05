# Wave – koppla databasen och bli admin

Wave hämtar sina poddar från en gratis Supabase-databas. Alla användare ser samma poddar. Bara konton som är admin kan lägga till och ta bort poddar, och det låses i databasen själv.

## 1. Skapa projektet
1. Gå till supabase.com och logga in.
2. Tryck på **New project**, döp det till `wave`, välj ett lösenord och regionen **North EU (Stockholm)**.

## 2. Skapa tabellerna
1. Öppna **SQL Editor** → **New query**.
2. Klistra in hela innehållet i `supabase/schema.sql` och tryck på **Run**.

## 3. Skapa ditt admin-konto
1. Gå till **Authentication → Users → Add user → Create new user**.
2. Skriv din e-post och ett lösenord, och kryssa i **Auto Confirm User**.
3. Gå tillbaka till **SQL Editor** och kör (med din e-post):
   ```sql
   insert into public.admins (user_id)
   select id from auth.users where email = 'DIN-EPOST@exempel.se';
   ```
4. Under **Authentication → Sign In / Providers → Email**: stäng av **Allow new users to sign up**, så att ingen annan kan skapa konton.

## 4. Koppla appen
1. Gå till **Project Settings → API** och kopiera **Project URL** och **anon public**-nyckeln.
2. Webbappen: öppna `docs/config.js` och fyll i båda värdena.
3. iPhone-appen: öppna `Wave/Config.swift` och fyll i samma värden.
4. Ladda upp ändringarna till GitHub.

Anon-nyckeln får ligga öppet i appen. Säkerheten sköts av reglerna i databasen: alla kan bara läsa, och bara admin kan ändra.

## 5. Lägg till poddar
I appen: **Profil → Logga in som admin → Hantera poddar → Lägg till podd**. Du kan söka i Apple Podcasts eller klistra in en RSS-länk.
