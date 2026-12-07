-- Ljudböcker i Athena
-- Kör den här filen en gång i Supabase: SQL Editor → New query → klistra in → Run.
-- Lägger till kolumnen "kind" i podcasts: 'podcast' (standard) eller 'audiobook'.

alter table public.podcasts
  add column if not exists kind text not null default 'podcast';

alter table public.podcasts
  drop constraint if exists podcasts_kind_check;
alter table public.podcasts
  add constraint podcasts_kind_check check (kind in ('podcast', 'audiobook'));

create index if not exists podcasts_kind_idx on public.podcasts (kind);

-- Säg åt API:t att läsa in den nya kolumnen direkt
notify pgrst, 'reload schema';
