-- Alertas de proximidade: quando entra um avistamento em `snake_historic`, os
-- outros usuários a até 10 km recebem um push (Edge Function notify-nearby).
--
-- Os dados do alerta ficam numa tabela própria, e não em `profiles`: a última
-- localização de cada pessoa só pode ser lida pela própria pessoa, e a RLS
-- desta tabela garante isso sem depender das políticas de `profiles`.
--
-- O app não escreve na tabela diretamente. Toda escrita passa pelas funções
-- abaixo, que arredondam a localização, desvinculam o token de outras contas e
-- não deixam o usuário mexer em `last_notified_at` (o anti-spam).
--
-- Rode este script uma vez no SQL Editor do Supabase, depois de 0002. É
-- idempotente: pode ser executado de novo sem erro nem perda de dados.

create table if not exists public.alert_subscriptions (
  profile_id uuid primary key references auth.users (id) on delete cascade,
  fcm_token text,
  lang text not null default 'pt' check (lang in ('pt', 'en')),
  notify_nearby boolean not null default true,
  -- Arredondadas para 2 casas (~1 km): basta para um raio de 10 km e não
  -- guarda o endereço exato de ninguém.
  last_lat double precision,
  last_lng double precision,
  last_location_at timestamptz,
  last_notified_at timestamptz,
  updated_at timestamptz not null default now()
);

-- Um aparelho, uma conta: quando alguém troca de conta no mesmo celular, o
-- token passa para a conta nova (ver register_alert_device).
create unique index if not exists alert_subscriptions_fcm_token_key
  on public.alert_subscriptions (fcm_token)
  where fcm_token is not null;

create index if not exists alert_subscriptions_location_idx
  on public.alert_subscriptions (last_lat, last_lng)
  where notify_nearby and fcm_token is not null;

-- Garante um único envio por avistamento, mesmo que o webhook dispare duas
-- vezes ou alguém chame a função de novo com o mesmo id.
create table if not exists public.alert_dispatches (
  historic_id bigint primary key,
  dispatched_at timestamptz not null default now()
);

alter table public.alert_subscriptions enable row level security;
alter table public.alert_dispatches enable row level security;

-- Leitura só da própria linha (a tela de Configurações lê o switch daqui).
drop policy if exists "alert_subscriptions_select_own" on public.alert_subscriptions;
create policy "alert_subscriptions_select_own"
  on public.alert_subscriptions
  for select
  to authenticated
  using (profile_id = auth.uid());

revoke all on public.alert_subscriptions from anon, authenticated;
grant select on public.alert_subscriptions to authenticated;
revoke all on public.alert_dispatches from anon, authenticated;


-- ---------------------------------------------------------------------------
-- Funções chamadas pelo app (usuário logado)
-- ---------------------------------------------------------------------------

-- Salva o token do aparelho e, quando vier, a última localização. Chamada ao
-- entrar na Home e quando o FCM renova o token.
create or replace function public.register_alert_device(
  p_fcm_token text,
  p_lang text default 'pt',
  p_lat double precision default null,
  p_lng double precision default null
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_lang text := case when p_lang = 'en' then 'en' else 'pt' end;
  v_has_location boolean := p_lat is not null and p_lng is not null
    and p_lat between -90 and 90 and p_lng between -180 and 180;
begin
  if v_uid is null then
    raise exception 'not authenticated';
  end if;

  if p_fcm_token is null or length(p_fcm_token) = 0 then
    raise exception 'fcm token required';
  end if;

  -- O aparelho deixou de ser de outra conta: ela não recebe mais por ele.
  update alert_subscriptions
     set fcm_token = null, updated_at = now()
   where fcm_token = p_fcm_token
     and profile_id <> v_uid;

  insert into alert_subscriptions as s
    (profile_id, fcm_token, lang, last_lat, last_lng, last_location_at)
  values (
    v_uid,
    p_fcm_token,
    v_lang,
    case when v_has_location then round(p_lat::numeric, 2)::double precision end,
    case when v_has_location then round(p_lng::numeric, 2)::double precision end,
    case when v_has_location then now() end
  )
  on conflict (profile_id) do update
    set fcm_token = excluded.fcm_token,
        lang = excluded.lang,
        -- Sem localização nova, a anterior continua valendo (até 30 dias).
        last_lat = coalesce(excluded.last_lat, s.last_lat),
        last_lng = coalesce(excluded.last_lng, s.last_lng),
        last_location_at = coalesce(excluded.last_location_at, s.last_location_at),
        updated_at = now();
end;
$$;

-- O switch "Receber alertas de serpentes próximas".
create or replace function public.set_nearby_alerts(p_enabled boolean)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'not authenticated';
  end if;

  insert into alert_subscriptions as s (profile_id, notify_nearby)
  values (v_uid, coalesce(p_enabled, true))
  on conflict (profile_id) do update
    set notify_nearby = excluded.notify_nearby,
        updated_at = now();
end;
$$;

-- Chamada antes de sair da conta: o aparelho para de receber alertas dela.
create or replace function public.clear_alert_device()
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if auth.uid() is null then
    return;
  end if;

  update alert_subscriptions
     set fcm_token = null, updated_at = now()
   where profile_id = auth.uid();
end;
$$;

revoke all on function public.register_alert_device(text, text, double precision, double precision) from public, anon;
revoke all on function public.set_nearby_alerts(boolean) from public, anon;
revoke all on function public.clear_alert_device() from public, anon;
grant execute on function public.register_alert_device(text, text, double precision, double precision) to authenticated;
grant execute on function public.set_nearby_alerts(boolean) to authenticated;
grant execute on function public.clear_alert_device() to authenticated;


-- ---------------------------------------------------------------------------
-- Função chamada pela Edge Function (service_role)
-- ---------------------------------------------------------------------------

-- Devolve quem deve ser avisado sobre o avistamento e, na mesma instrução,
-- marca `last_notified_at`, para que dois avistamentos simultâneos não mandem
-- dois pushes para a mesma pessoa.
--
-- Distância por Haversine (raio da Terra 6371 km), sem PostGIS. Antes dela, um
-- filtro de caixa em graus descarta quase todo mundo de forma barata. A folga
-- de 0,01° cobre o arredondamento das localizações salvas.
--
-- O cooldown é um parâmetro: a Edge Function lê o valor do secret
-- ALERT_COOLDOWN_MINUTES (padrão 30) e passa aqui.
create or replace function public.nearby_alert_recipients(
  p_historic_id bigint,
  p_radius_km double precision default 10,
  p_cooldown_minutes integer default 30,
  p_location_max_age_days integer default 30
)
returns table (profile_id uuid, fcm_token text, lang text)
language plpgsql
security definer
set search_path = public
as $$
-- As colunas de retorno têm o mesmo nome das da tabela.
#variable_conflict use_column
declare
  v_lat double precision;
  v_lng double precision;
  v_author uuid;
  v_dlat double precision;
  v_dlng double precision;
begin
  select h.latitude::double precision, h.longitude::double precision, h.profiles_id
    into v_lat, v_lng, v_author
    from snake_historic h
   where h.id = p_historic_id;

  -- Registro inexistente ou salvo sem localização (fora do mapa): ninguém é
  -- avisado.
  if v_lat is null or v_lng is null then
    return;
  end if;

  insert into alert_dispatches (historic_id)
  values (p_historic_id)
  on conflict do nothing;

  if not found then
    return; -- este avistamento já foi processado
  end if;

  v_dlat := p_radius_km / 111.0 + 0.01;
  v_dlng := p_radius_km / (111.0 * greatest(cos(radians(v_lat)), 0.01)) + 0.01;

  return query
  with candidates as (
    select s.profile_id
      from alert_subscriptions s
     where s.notify_nearby
       and s.fcm_token is not null
       and s.profile_id is distinct from v_author
       and s.last_location_at >= now() - make_interval(days => p_location_max_age_days)
       and (s.last_notified_at is null
            or s.last_notified_at < now() - make_interval(mins => p_cooldown_minutes))
       and s.last_lat between v_lat - v_dlat and v_lat + v_dlat
       and s.last_lng between v_lng - v_dlng and v_lng + v_dlng
       and 2 * 6371 * asin(sqrt(
             power(sin(radians(s.last_lat - v_lat) / 2), 2)
             + cos(radians(v_lat)) * cos(radians(s.last_lat))
               * power(sin(radians(s.last_lng - v_lng) / 2), 2)
           )) <= p_radius_km
     for update of s skip locked
  )
  update alert_subscriptions s
     set last_notified_at = now()
    from candidates c
   where s.profile_id = c.profile_id
  returning s.profile_id, s.fcm_token, s.lang;
end;
$$;

revoke all on function public.nearby_alert_recipients(bigint, double precision, integer, integer) from public, anon, authenticated;
grant execute on function public.nearby_alert_recipients(bigint, double precision, integer, integer) to service_role;
