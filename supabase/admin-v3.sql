-- Fler adminfunktioner i Athena: dölja poddar/ljudböcker och ändra ordning
-- Kör den här filen en gång i Supabase: SQL Editor → New query → klistra in → Run.

-- Dold = finns kvar i databasen men visas inte i appen (bara admin ser den)
alter table public.podcasts
  add column if not exists hidden boolean not null default false;

-- Sätter ordningen på en gång: första id:t i listan hamnar överst
create or replace function public.admin_set_order(p_ids uuid[])
returns void
language plpgsql security definer set search_path = public
as $$
begin
  if not public.is_admin() then raise exception 'Bara admin får ändra ordningen'; end if;
  update public.podcasts p
     set sort_order = o.pos
    from unnest(p_ids) with ordinality as o(id, pos)
   where p.id = o.id;
end $$;

revoke all on function public.admin_set_order(uuid[]) from public, anon;
grant execute on function public.admin_set_order(uuid[]) to authenticated;

-- Säg åt API:t att läsa in ändringarna direkt
notify pgrst, 'reload schema';
