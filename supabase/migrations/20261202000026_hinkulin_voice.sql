-- Hlas maskota Hinkulína (Speko, hlas „Jan“).
--
-- Serverová funkce hinkulin-voice namluví text a uloží zvuk do soukromého
-- úložiště „hinkulin-voice“ pod otiskem textu (sha-256). Stejná věta se
-- namlouvá jen jednou, pak se jen přehrává z uložené kopie.
--
-- Nová namluvení hlídá denní limit: nejvýš 60 na uživatele a 300 celkem.
-- Klíč ke Speko je jen v tajných proměnných serverové funkce, nikdy
-- v aplikaci ani v repozitáři. Uživatelé k tabulce ani funkci nemají
-- přístup – volá je jen serverová funkce servisním klíčem.

insert into storage.buckets (id, name, public)
values ('hinkulin-voice', 'hinkulin-voice', false)
on conflict (id) do nothing;

create table if not exists public.hinkulin_voice_usage (
  day date not null,
  user_id uuid not null,
  renders integer not null default 0,
  primary key (day, user_id)
);

alter table public.hinkulin_voice_usage enable row level security;
revoke all on public.hinkulin_voice_usage from anon, authenticated;

-- Zarezervuje jedno nové namluvení. Vrací true, když se vejde do limitů.
create or replace function public.hinkulin_voice_reserve(
  p_user uuid,
  p_user_limit integer default 60,
  p_total_limit integer default 300
)
returns boolean
language plpgsql
security definer
set search_path to 'public'
as $$
declare
  today date := (now() at time zone 'Europe/Prague')::date;
  mine integer;
  total integer;
begin
  if p_user is null then
    return false;
  end if;
  -- Souběžné požadavky se řadí za sebou, aby limit nešel přečerpat.
  perform pg_advisory_xact_lock(hashtext('hinkulin_voice_reserve'));
  select coalesce(sum(renders), 0) into total
    from public.hinkulin_voice_usage where day = today;
  select coalesce(renders, 0) into mine
    from public.hinkulin_voice_usage where day = today and user_id = p_user;
  if coalesce(mine, 0) >= p_user_limit or total >= p_total_limit then
    return false;
  end if;
  insert into public.hinkulin_voice_usage (day, user_id, renders)
  values (today, p_user, 1)
  on conflict (day, user_id)
  do update set renders = public.hinkulin_voice_usage.renders + 1;
  return true;
end;
$$;

revoke all on function public.hinkulin_voice_reserve(uuid, integer, integer)
  from public, anon, authenticated;
do $$
begin
  if exists (select 1 from pg_roles where rolname = 'service_role') then
    grant execute on function public.hinkulin_voice_reserve(uuid, integer, integer)
      to service_role;
    grant select, insert, update on public.hinkulin_voice_usage to service_role;
  end if;
end;
$$;
