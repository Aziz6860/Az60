-- ============================================================================
-- NAVI - Partage de capacite (Backhaul Sharing)
-- Le tableau public.trips existe deja (carte). On l'etend avec les champs
-- necessaires au partage de capacite, puis on ajoute une fonction de
-- reservation atomique (verrouillage de ligne) pour eviter la surreservation.
-- A executer dans Supabase SQL Editor. Re-executable.
-- ============================================================================

begin;

alter table public.trips
  add column if not exists origin text,
  add column if not exists departure_time timestamptz,
  add column if not exists total_capacity numeric(10, 2) not null default 0,
  add column if not exists occupied_capacity numeric(10, 2) not null default 0,
  add column if not exists available_capacity numeric(10, 2) not null default 0,
  add column if not exists price_per_kg numeric(10, 2) not null default 0;

-- ---------------------------------------------------------------------------
-- Reservation de capacite par un commercant connecte.
-- Retourne la ligne trips mise a jour.
-- ---------------------------------------------------------------------------
create or replace function public.book_backhaul_capacity(
  p_trip_id uuid,
  p_weight numeric
)
returns public.trips
language plpgsql
security definer
set search_path = public
as $$
declare
  v_trip public.trips;
  v_remaining numeric(12, 2);
begin
  if auth.uid() is null then
    raise exception 'Authentification requise.' using errcode = '42501';
  end if;

  if p_weight is null or p_weight <= 0 then
    raise exception 'Le poids à réserver doit être supérieur à 0.' using errcode = '22023';
  end if;

  select * into v_trip
  from public.trips
  where id = p_trip_id
  for update;

  if not found then
    raise exception 'Trajet introuvable.' using errcode = 'P0002';
  end if;

  if lower(coalesce(v_trip.status, '')) <> 'available' then
    raise exception 'Ce trajet n''est plus disponible.' using errcode = '22023';
  end if;

  if coalesce(v_trip.available_capacity, 0) < p_weight then
    raise exception 'Capacité insuffisante : il reste % kg disponibles.',
      round(coalesce(v_trip.available_capacity, 0), 2)
      using errcode = '22023';
  end if;

  v_remaining := coalesce(v_trip.available_capacity, 0) - p_weight;

  update public.trips
     set available_capacity = v_remaining,
         occupied_capacity = coalesce(v_trip.occupied_capacity, 0) + p_weight,
         status = case when v_remaining <= 0 then 'full' else 'available' end,
         updated_at = now()
   where id = p_trip_id
   returning * into v_trip;

  return v_trip;
end;
$$;

revoke all on function public.book_backhaul_capacity(uuid, numeric) from public;
grant execute on function public.book_backhaul_capacity(uuid, numeric) to authenticated, service_role;

-- ---------------------------------------------------------------------------
-- Deux trajets de demonstration sur l'axe Kadiolo -> Sikasso.
-- Idempotent : on ne reinitialise pas les capacites lors d'une re-execution.
-- ---------------------------------------------------------------------------
insert into public.trips (
  id, driver_id, driver_name, truck_plate, vehicle_type, latitude, longitude,
  origin, destination, departure_time,
  total_capacity, occupied_capacity, available_capacity, price_per_kg, status
)
values
  (
    'b0000000-0000-4000-8000-000000000001', null, 'Moussa Sanogo', 'NAVI-BH-01', 'truck',
    10.5500, -6.7500, 'Kadiolo', 'Sikasso', now() + interval '1 day',
    10000, 4000, 6000, 250, 'available'
  ),
  (
    'b0000000-0000-4000-8000-000000000002', null, 'Bakary Coulibaly', 'NAVI-BH-02', 'tricycle',
    10.5480, -6.7480, 'Kadiolo', 'Sikasso', now() + interval '1 day 2 hours',
    500, 100, 400, 120, 'available'
  )
on conflict (id) do nothing;

commit;
