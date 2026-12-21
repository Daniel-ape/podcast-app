-- Widgeten "Fortsätt lyssna": vad som spelas på varje telefon (bara titel, podd, omslag och hur långt man kommit).
-- Kör det här en gång i Supabase → SQL Editor.
create table if not exists public.widget_state (
  device text primary key,          -- telefonens leverantörs-ID (slumpmässigt, inget namn eller konto)
  title text not null,
  podcast text,
  art text,
  progress double precision default 0,
  minutes_left integer default 0,
  updated_at timestamptz default now()
);

alter table public.widget_state enable row level security;

-- Appen och widgeten använder den offentliga nyckeln: de får läsa och skriva sin egen rad
drop policy if exists "widget read" on public.widget_state;
drop policy if exists "widget insert" on public.widget_state;
drop policy if exists "widget update" on public.widget_state;
create policy "widget read" on public.widget_state for select to anon using (true);
create policy "widget insert" on public.widget_state for insert to anon with check (true);
create policy "widget update" on public.widget_state for update to anon using (true) with check (true);

-- Widgetens knappar och tidslinje: spelar det, var man är, hur långt avsnittet är och hastigheten
alter table public.widget_state add column if not exists playing boolean default false;
alter table public.widget_state add column if not exists position double precision default 0;
alter table public.widget_state add column if not exists duration double precision default 0;
alter table public.widget_state add column if not exists rate double precision default 1;
