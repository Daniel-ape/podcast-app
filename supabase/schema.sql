-- Wave – databas för poddkatalogen
-- Kör hela filen i Supabase: SQL Editor → New query → klistra in → Run.

-- Poddarna som admin har lagt till (alla användare ser dessa)
create table if not exists public.podcasts (
  id          uuid primary key default gen_random_uuid(),
  feed_url    text not null unique,
  title       text not null,
  author      text not null default '',
  artwork_url text,
  category    text,
  summary     text,
  sort_order  integer not null default 0,
  created_at  timestamptz not null default now()
);

-- Vilka konton som är admin
create table if not exists public.admins (
  user_id uuid primary key references auth.users (id) on delete cascade
);

-- Hjälpfunktion: är den inloggade användaren admin?
create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (select 1 from public.admins where user_id = auth.uid());
$$;

-- Säkerhetsregler: alla får läsa poddarna, bara admin får ändra
alter table public.podcasts enable row level security;
alter table public.admins   enable row level security;

drop policy if exists "Alla kan läsa poddar"     on public.podcasts;
drop policy if exists "Admin kan lägga till"      on public.podcasts;
drop policy if exists "Admin kan ändra"           on public.podcasts;
drop policy if exists "Admin kan ta bort"         on public.podcasts;
drop policy if exists "Se sin egen admin-rad"     on public.admins;

create policy "Alla kan läsa poddar" on public.podcasts
  for select using (true);

create policy "Admin kan lägga till" on public.podcasts
  for insert with check (public.is_admin());

create policy "Admin kan ändra" on public.podcasts
  for update using (public.is_admin()) with check (public.is_admin());

create policy "Admin kan ta bort" on public.podcasts
  for delete using (public.is_admin());

-- Ett konto kan bara se om det själv är admin (ingen kan läsa listan över admins)
create policy "Se sin egen admin-rad" on public.admins
  for select using (user_id = auth.uid());

-- Ingen policy för insert/update/delete på admins:
-- admins läggs bara till här i SQL Editor, aldrig från appen.

-- ─────────────────────────────────────────────────────────────
-- GÖR DIG SJÄLV TILL ADMIN (kör efter att du skapat ditt konto):
--   insert into public.admins (user_id)
--   select id from auth.users where email = 'DIN-EPOST@exempel.se';
-- ─────────────────────────────────────────────────────────────
