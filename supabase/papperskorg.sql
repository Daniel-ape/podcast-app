-- Papperskorg för Athena: "Ta bort" i adminpanelen lägger poddar och ljudböcker här i stället för att radera dem.
-- De syns inte i appen, men kan återställas från Adminpanelen → Papperskorg.
-- Kör den här filen en gång i Supabase: SQL Editor → New query → klistra in → Run.

alter table public.podcasts
  add column if not exists deleted_at timestamptz;

-- Skydd: en podd kan bara raderas på riktigt om den redan ligger i papperskorgen.
-- Då kan inget (inte heller ett felaktigt knapptryck) radera en podd direkt.
create or replace function public.podcasts_only_delete_from_trash()
returns trigger
language plpgsql
as $$
begin
  if old.deleted_at is null then
    raise exception 'Lägg den i papperskorgen först (deleted_at).';
  end if;
  return old;
end;
$$;

drop trigger if exists podcasts_only_delete_from_trash on public.podcasts;
create trigger podcasts_only_delete_from_trash
  before delete on public.podcasts
  for each row execute function public.podcasts_only_delete_from_trash();

notify pgrst, 'reload schema';
