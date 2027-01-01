-- ============================================================================
-- NAVI - extension du schema Supabase existant (users, drivers, trips, shipments)
-- A executer APRES 0001_realtime_push.sql dans le SQL Editor de Supabase.
-- Le script est re-executable sans risque.
-- ============================================================================

begin;

-- ---------------------------------------------------------------------------
-- 1. Colonnes manquantes
-- ---------------------------------------------------------------------------
alter table public.users
  add column if not exists age integer,
  add column if not exists updated_at timestamptz not null default now();

alter table public.drivers
  add column if not exists full_name text,
  add column if not exists phone_number text,
  add column if not exists vehicle_plate text,
  add column if not exists is_online boolean not null default true,
  add column if not exists current_lat double precision,
  add column if not exists current_lon double precision,
  add column if not exists updated_at timestamptz not null default now();

alter table public.trips
  add column if not exists vehicle_type text not null default 'truck',
  add column if not exists driver_id uuid,
  add column if not exists updated_at timestamptz not null default now();

alter table public.shipments
  add column if not exists tracking_code text,
  add column if not exists cargo_description text,
  add column if not exists weight_tons numeric(10, 2) not null default 0,
  add column if not exists total_cash_amount_fcfa bigint not null default 0,
  add column if not exists required_vehicle_type text not null default 'truck',
  add column if not exists shipper_id uuid,
  add column if not exists shipper_name text,
  add column if not exists shipper_phone text,
  add column if not exists driver_id uuid,
  add column if not exists driver_name text,
  add column if not exists driver_phone text,
  add column if not exists truck_plate text,
  add column if not exists accepted_at timestamptz,
  add column if not exists arrived_at timestamptz,
  add column if not exists delivered_at timestamptz,
  add column if not exists updated_at timestamptz not null default now();

-- Le statut 'arrived' est ajoute aux statuts existants (pending, assigned,
-- in_transit, delivered, cancelled) pour signaler l'arrivee du camion.
alter table public.shipments drop constraint if exists shipments_status_check;
alter table public.shipments add constraint shipments_status_check
  check (status in ('pending', 'assigned', 'in_transit', 'arrived', 'delivered', 'cancelled'));

-- ---------------------------------------------------------------------------
-- 2. Row Level Security
-- ---------------------------------------------------------------------------
alter table public.users enable row level security;
alter table public.drivers enable row level security;
alter table public.trips enable row level security;
alter table public.shipments enable row level security;

-- users : chacun lit et modifie uniquement son propre profil
drop policy if exists navi_users_select_own on public.users;
create policy navi_users_select_own on public.users
  for select to authenticated using (id = auth.uid());

drop policy if exists navi_users_insert_own on public.users;
create policy navi_users_insert_own on public.users
  for insert to authenticated with check (id = auth.uid());

drop policy if exists navi_users_update_own on public.users;
create policy navi_users_update_own on public.users
  for update to authenticated using (id = auth.uid()) with check (id = auth.uid());

-- drivers : profils visibles par les utilisateurs connectes, modifiables par leur proprietaire
drop policy if exists navi_drivers_select_auth on public.drivers;
create policy navi_drivers_select_auth on public.drivers
  for select to authenticated using (true);

drop policy if exists navi_drivers_insert_own on public.drivers;
create policy navi_drivers_insert_own on public.drivers
  for insert to authenticated with check (user_id = auth.uid());

drop policy if exists navi_drivers_update_own on public.drivers;
create policy navi_drivers_update_own on public.drivers
  for update to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());

-- trips : lecture publique (carte), ecriture par les utilisateurs connectes
drop policy if exists navi_trips_select_all on public.trips;
create policy navi_trips_select_all on public.trips
  for select to anon, authenticated using (true);

drop policy if exists navi_trips_insert_auth on public.trips;
create policy navi_trips_insert_auth on public.trips
  for insert to authenticated with check (true);

drop policy if exists navi_trips_update_auth on public.trips;
create policy navi_trips_update_auth on public.trips
  for update to authenticated using (true) with check (true);

drop policy if exists navi_trips_delete_auth on public.trips;
create policy navi_trips_delete_auth on public.trips
  for delete to authenticated using (true);

-- shipments : lecture par les utilisateurs connectes, creation par le commercant, mise a jour par les acteurs
drop policy if exists navi_shipments_select_auth on public.shipments;
create policy navi_shipments_select_auth on public.shipments
  for select to authenticated using (true);

drop policy if exists navi_shipments_insert_shipper on public.shipments;
create policy navi_shipments_insert_shipper on public.shipments
  for insert to authenticated
  with check (shipper_id = auth.uid() and trader_id = auth.uid());

drop policy if exists navi_shipments_update_auth on public.shipments;
create policy navi_shipments_update_auth on public.shipments
  for update to authenticated using (true) with check (true);

drop policy if exists navi_shipments_delete_own on public.shipments;
create policy navi_shipments_delete_own on public.shipments
  for delete to authenticated using (shipper_id = auth.uid());

-- ---------------------------------------------------------------------------
-- 3. Notifications push sur les changements d'expedition
--    (necessite 0001_realtime_push.sql)
-- ---------------------------------------------------------------------------
create or replace function public.navi_notify_shipment_change()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_status text;
  v_title  text;
  v_body   text;
begin
  if new.shipper_id is null then
    return new;
  end if;
  if tg_op <> 'UPDATE' or new.status is not distinct from old.status then
    return new;
  end if;

  v_status := upper(coalesce(new.status, ''));

  if v_status = 'ASSIGNED' or v_status = 'ACCEPTED' then
    v_title := 'Votre expedition a ete acceptee';
    v_body  := format(
      'Le chauffeur %s (%s) a accepte l''expedition %s.',
      coalesce(new.driver_name, 'NAVI'),
      coalesce(new.truck_plate, new.required_vehicle_type, 'vehicule'),
      coalesce(new.tracking_code, new.id::text)
    );
  elsif v_status = 'IN_TRANSIT' then
    v_title := 'Expedition en route';
    v_body  := format(
      'Le camion %s est en route vers %s.',
      coalesce(new.truck_plate, 'NAVI'),
      coalesce(new.destination, 'la destination')
    );
  elsif v_status = 'ARRIVED' then
    v_title := 'Camion arrive';
    v_body  := format(
      'Le camion %s est arrive a destination (%s).',
      coalesce(new.truck_plate, 'NAVI'),
      coalesce(new.destination, 'arrivee')
    );
  elsif v_status = 'DELIVERED' then
    v_title := 'Expedition livree';
    v_body  := format(
      'L''expedition %s a bien ete livree.',
      coalesce(new.tracking_code, new.id::text)
    );
  else
    v_title := 'Mise a jour de l''expedition';
    v_body  := format('Le statut de l''expedition %s est maintenant : %s.', coalesce(new.tracking_code, new.id::text), new.status);
  end if;

  begin
    perform public.realtime_push_send(
      p_user  => new.shipper_id,
      p_key   => 'shipment:' || new.id::text || ':' || lower(v_status),
      p_title => v_title,
      p_body  => v_body,
      p_data  => jsonb_build_object(
        'shipment_id', new.id,
        'status', new.status,
        'route', '/shipments'
      )
    );
  exception when others then
    -- Ne jamais bloquer la mise a jour de l'expedition si l'envoi echoue.
    raise warning 'navi_notify_shipment_change: %', sqlerrm;
  end;

  return new;
end;
$$;

drop trigger if exists navi_shipments_notify on public.shipments;
create trigger navi_shipments_notify
  after update of status on public.shipments
  for each row
  when (old.status is distinct from new.status)
  execute function public.navi_notify_shipment_change();

-- ---------------------------------------------------------------------------
-- 4. Realtime (mise a jour live des listes et de la carte)
-- ---------------------------------------------------------------------------
do $$
declare
  t text;
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    foreach t in array array['shipments', 'trips'] loop
      if not exists (
        select 1 from pg_publication_tables
        where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = t
      ) then
        execute format('alter publication supabase_realtime add table public.%I', t);
      end if;
    end loop;
  end if;
end
$$;

commit;
