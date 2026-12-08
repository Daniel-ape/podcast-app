-- Språk för poddar och ljudböcker i Athena (sv, fi, en). Tomt = appen gissar själv.
-- Kör den här filen en gång i Supabase: SQL Editor → New query → klistra in → Run.

alter table public.podcasts
  add column if not exists language text;

alter table public.podcasts
  drop constraint if exists podcasts_language_check;
alter table public.podcasts
  add constraint podcasts_language_check check (language is null or language in ('sv', 'fi', 'en'));

notify pgrst, 'reload schema';
