-- Athena – fler admin-funktioner (utvalda poddar, meddelande till alla, hantera admins)
-- Kör hela filen EN gång i Supabase: SQL Editor → New query → klistra in → Run.
-- Det går bra att köra den igen, den förstör inget.

-- 1. Utvalda poddar ---------------------------------------------------------
alter table public.podcasts add column if not exists featured boolean not null default false;

-- 2. Meddelande till alla (en enda rad) -----------------------------------
create table if not exists public.announcement (
  id         int primary key default 1 check (id = 1),
  message    text not null default '',
  active     boolean not null default false,
  updated_at timestamptz not null default now()
);
insert into public.announcement (id) values (1) on conflict (id) do nothing;

alter table public.announcement enable row level security;
drop policy if exists "Alla kan läsa meddelandet" on public.announcement;
drop policy if exists "Admin kan ändra meddelandet" on public.announcement;
create policy "Alla kan läsa meddelandet" on public.announcement
  for select using (true);
create policy "Admin kan ändra meddelandet" on public.announcement
  for update using (public.is_admin()) with check (public.is_admin());

-- 3. Hantera admins från appen ---------------------------------------------
-- Bara den som redan är admin kan se, lägga till eller ta bort admins.

create or replace function public.admin_list()
returns table (user_id uuid, email text)
language plpgsql stable security definer set search_path = public
as $$
begin
  if not public.is_admin() then raise exception 'Bara admin får se listan'; end if;
  return query select a.user_id, u.email::text from public.admins a join auth.users u on u.id = a.user_id order by u.email;
end $$;

create or replace function public.admin_add(p_email text)
returns void
language plpgsql security definer set search_path = public
as $$
declare uid uuid;
begin
  if not public.is_admin() then raise exception 'Bara admin får lägga till admins'; end if;
  select id into uid from auth.users where lower(email) = lower(trim(p_email));
  if uid is null then raise exception 'Det finns inget konto med e-posten %', p_email; end if;
  insert into public.admins (user_id) values (uid) on conflict do nothing;
end $$;

create or replace function public.admin_remove(p_user uuid)
returns void
language plpgsql security definer set search_path = public
as $$
begin
  if not public.is_admin() then raise exception 'Bara admin får ta bort admins'; end if;
  if p_user = auth.uid() then raise exception 'Du kan inte ta bort dig själv'; end if;
  delete from public.admins where user_id = p_user;
end $$;

revoke all on function public.admin_list() from public, anon;
revoke all on function public.admin_add(text) from public, anon;
revoke all on function public.admin_remove(uuid) from public, anon;
grant execute on function public.admin_list() to authenticated;
grant execute on function public.admin_add(text) to authenticated;
grant execute on function public.admin_remove(uuid) to authenticated;
