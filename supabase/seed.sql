-- ============================================================================
-- Fodder Sense — DEMO / SAMPLE DATA (idempotent: safe to run again)
-- ============================================================================
-- Run this AFTER schema.sql (Supabase Dashboard -> SQL Editor -> paste -> Run).
--
-- What it creates:
--   * demo controller   ESP32-DEMO-01  (API key: fodder-demo-device-key-2026)
--   * 7 days of sensor readings, 30 days of water usage, pump activity log
--   * 2 growing trays + growth cycles (one active, one harvested)
--   * 3 watering schedules, 4 notifications, 2 contact messages
--
-- Notes:
--   * Users are NOT created here (the users table is untouched). Log in with
--     the admin account bootstrapped from ADMIN_EMAIL / ADMIN_PASSWORD at
--     first boot (see supabase/SETUP.md).
--   * Re-running this file refreshes the demo rows in place (same ids).
--   * Run seed_clear.sql to remove everything this file creates.
-- ============================================================================

begin;

-- ---------------------------------------------------------------------------
-- 1) Settings (only created if missing; existing farm settings are kept)
-- ---------------------------------------------------------------------------
insert into public.settings (key, farm_name, farm_location, system_enabled, pump_mode, thresholds, water_config, alerts)
values (
  'global',
  'Fodder Sense Demo Farm',
  'Coimbatore, Tamil Nadu',
  true,
  'auto',
  '{
    "minWaterLevel": 20,
    "warningWaterLevel": 35,
    "minTemp": 18,
    "maxTemp": 32,
    "highHumiditySkip": 85,
    "highTempBoostTemp": 29,
    "highTempBoostFactor": 1.5,
    "maxPumpRunSeconds": 180,
    "sensorOfflineTimeoutSeconds": 120
  }'::jsonb,
  '{
    "traditionalBaselineLitersPerDay": 50,
    "pumpFlowRateLitersPerMinute": 2.4,
    "defaultCycleDays": 8,
    "tankHeightCm": 42
  }'::jsonb,
  '{ "emailEnabled": false, "emailTo": "" }'::jsonb
)
on conflict (key) do nothing;

-- ---------------------------------------------------------------------------
-- 2) Demo controller
--    Device id : ESP32-DEMO-01
--    API key   : fodder-demo-device-key-2026   (only its SHA-256 hash is stored)
-- ---------------------------------------------------------------------------
insert into public.devices (
  device_id, name, type, api_key_hash, api_key_prefix, status, last_seen_at,
  firmware_version, ip_address, rssi, sensors, current_pump_state,
  pending_command, last_source, created_at
)
values (
  'ESP32-DEMO-01',
  'Demo ESP32 Rack Controller',
  'ESP32',
  '7cb369a2794d2bb6c918c24d1162ccb63634d1d3f2732acd2e21291b04a0c3b5',
  'fodder-demo-',
  'online',
  now(),
  '1.0.0-demo',
  '192.168.1.50',
  -62,
  jsonb_build_object(
    'dht22', jsonb_build_object('status', 'online', 'lastSeenAt', now(), 'message', 'Reading normally'),
    'waterLevel', jsonb_build_object('status', 'online', 'lastSeenAt', now(), 'message', 'Reading normally'),
    'pumpRelay', jsonb_build_object('status', 'online', 'lastSeenAt', now(), 'message', 'Standby ready')
  ),
  '{}'::jsonb,
  null,
  'sample',
  now()
)
on conflict (device_id) do update set
  name = excluded.name,
  type = excluded.type,
  api_key_hash = excluded.api_key_hash,
  api_key_prefix = excluded.api_key_prefix,
  status = 'online',
  last_seen_at = now(),
  firmware_version = excluded.firmware_version,
  ip_address = excluded.ip_address,
  rssi = excluded.rssi,
  sensors = excluded.sensors,
  current_pump_state = '{}'::jsonb,
  pending_command = null,
  last_source = 'sample';

-- ---------------------------------------------------------------------------
-- 3) Sensor readings: last 6 days hourly + last hour every 10 minutes
-- ---------------------------------------------------------------------------
delete from public.sensor_readings
where device_id = 'ESP32-DEMO-01' and source = 'sample';

insert into public.sensor_readings (
  device_id, temperature, humidity, water_level, water_level_cm,
  flow_rate_lpm, pump_on, sensor_status, source, recorded_at
)
select
  'ESP32-DEMO-01',
  round((
    26.5
    + 3.5 * sin(2 * pi() * ((extract(epoch from s.ts) / 3600.0) - 9) / 24)
    + 0.4 * sin(extract(epoch from s.ts) / 3600.0 * 1.7)
  )::numeric, 1)::double precision as temperature,
  round((
    68
    - 9 * sin(2 * pi() * ((extract(epoch from s.ts) / 3600.0) - 9) / 24)
    + 1.5 * cos(extract(epoch from s.ts) / 3600.0 * 0.9)
  )::numeric, 1)::double precision as humidity,
  round((
    72 + 6 * sin(extract(epoch from s.ts) / 3600.0 * 0.35)
  )::numeric, 1)::double precision as water_level,
  round((
    42 * (1 - (72 + 6 * sin(extract(epoch from s.ts) / 3600.0 * 0.35)) / 100.0)
  )::numeric, 1)::double precision as water_level_cm,
  0,
  false,
  '{"dht22": "online", "waterLevel": "online", "pumpRelay": "online"}'::jsonb,
  'sample',
  s.ts
from (
  select generate_series(
    date_trunc('hour', now()) - interval '6 days',
    date_trunc('hour', now()) - interval '1 hour',
    interval '1 hour'
  ) as ts
  union all
  select generate_series(
    date_trunc('hour', now()) - interval '50 minutes',
    now() - interval '1 minute',
    interval '10 minutes'
  ) as ts
) as s
order by s.ts asc;

-- ---------------------------------------------------------------------------
-- 4) Trays + growth cycles
-- ---------------------------------------------------------------------------
insert into public.growth_cycles (
  id, tray_number, cycle_number, seed_type, seed_weight_kg, cycle_days,
  sowing_date, expected_harvest_date, actual_harvest_date, status,
  yield_kg, water_used_liters, notes, created_at, updated_at
)
values
  (
    'a0000000-0000-4000-8000-000000000001', 1, 1, 'Maize (Corn)', 1.5, 8,
    now() - interval '12 days', now() - interval '4 days', now() - interval '4 days', 'harvested',
    5.8, 24.5, 'Sample harvested cycle', now() - interval '12 days', now() - interval '4 days'
  ),
  (
    'a0000000-0000-4000-8000-000000000002', 1, 2, 'Maize (Corn)', 1.5, 8,
    now() - interval '4 days', now() + interval '4 days', null, 'active',
    null, 9.6, 'Sample active cycle (growing stage)', now() - interval '4 days', now()
  ),
  (
    'a0000000-0000-4000-8000-000000000003', 2, 1, 'Fenugreek (Methi)', 1.2, 6,
    now() - interval '5 days', now() + interval '1 day', null, 'active',
    null, 7.8, 'Sample active cycle (almost ready to harvest)', now() - interval '5 days', now()
  )
on conflict (id) do update set
  tray_number = excluded.tray_number,
  cycle_number = excluded.cycle_number,
  seed_type = excluded.seed_type,
  seed_weight_kg = excluded.seed_weight_kg,
  cycle_days = excluded.cycle_days,
  sowing_date = excluded.sowing_date,
  expected_harvest_date = excluded.expected_harvest_date,
  actual_harvest_date = excluded.actual_harvest_date,
  status = excluded.status,
  yield_kg = excluded.yield_kg,
  water_used_liters = excluded.water_used_liters,
  notes = excluded.notes;

insert into public.trays (
  id, tray_number, name, seed_type, seed_weight_kg, sowing_date,
  cycle_days, status, current_cycle_id, notes, created_at
)
values
  (
    'b0000000-0000-4000-8000-000000000001', 1, 'Fodder Tray 1 — Maize', 'Maize (Corn)', 1.5,
    now() - interval '4 days', 8, 'active', 'a0000000-0000-4000-8000-000000000002',
    'Sample tray: day 5 of 8 (growing stage)', now() - interval '4 days'
  ),
  (
    'b0000000-0000-4000-8000-000000000002', 2, 'Fodder Tray 2 — Fenugreek', 'Fenugreek (Methi)', 1.2,
    now() - interval '5 days', 6, 'active', 'a0000000-0000-4000-8000-000000000003',
    'Sample tray: ready to harvest soon', now() - interval '5 days'
  )
on conflict (tray_number) do update set
  name = excluded.name,
  seed_type = excluded.seed_type,
  seed_weight_kg = excluded.seed_weight_kg,
  sowing_date = excluded.sowing_date,
  cycle_days = excluded.cycle_days,
  status = excluded.status,
  current_cycle_id = excluded.current_cycle_id,
  notes = excluded.notes;

update public.growth_cycles
   set tray_id = t.id
  from public.trays t
 where public.growth_cycles.tray_number = t.tray_number
   and public.growth_cycles.id in (
     'a0000000-0000-4000-8000-000000000001',
     'a0000000-0000-4000-8000-000000000002',
     'a0000000-0000-4000-8000-000000000003'
   );

-- ---------------------------------------------------------------------------
-- 5) Watering schedules
-- ---------------------------------------------------------------------------
insert into public.schedules (
  id, name, time, duration_seconds, days_of_week, enabled,
  adaptive_enabled, notes, created_at, updated_at
)
values
  (
    'c0000000-0000-4000-8000-000000000001', 'Morning Mist', '06:00', 45,
    '{0,1,2,3,4,5,6}', true, true, 'Sample schedule (adaptive)', now(), now()
  ),
  (
    'c0000000-0000-4000-8000-000000000002', 'Midday Boost', '12:30', 60,
    '{1,2,3,4,5,6}', true, true, 'Sample schedule (adaptive, Mon-Sat)', now(), now()
  ),
  (
    'c0000000-0000-4000-8000-000000000003', 'Evening Mist', '18:00', 45,
    '{0,1,2,3,4,5,6}', true, false, 'Sample schedule (fixed duration)', now(), now()
  )
on conflict (id) do update set
  name = excluded.name,
  time = excluded.time,
  duration_seconds = excluded.duration_seconds,
  days_of_week = excluded.days_of_week,
  enabled = true,
  adaptive_enabled = excluded.adaptive_enabled,
  notes = excluded.notes,
  last_run_at = null,
  last_run_key = '',
  last_outcome = '';

-- ---------------------------------------------------------------------------
-- 6) Daily water usage: last 30 days (including today)
-- ---------------------------------------------------------------------------
insert into public.water_usage (
  date, liters_used, baseline_liters, pump_run_count, total_pump_seconds,
  avg_temp, avg_humidity, source
)
select
  to_char(d.day::date, 'YYYY-MM-DD'),
  round((r.runs * r.seconds / 60.0 * 2.4)::numeric, 2)::double precision,
  50,
  r.runs,
  r.runs * r.seconds,
  round((26 + 2.5 * sin(extract(doy from d.day) / 365.0 * 2 * pi()))::numeric, 1)::double precision,
  round((68 - 5 * sin(extract(doy from d.day) / 365.0 * 2 * pi()))::numeric, 1)::double precision,
  'sample'
from generate_series(current_date - 29, current_date, interval '1 day') as d(day)
cross join lateral (
  select
    3 + (extract(day from d.day)::int % 3) as runs,
    45 + (extract(day from d.day)::int % 4) * 5 as seconds
) as r
on conflict (date) do update set
  liters_used = excluded.liters_used,
  baseline_liters = excluded.baseline_liters,
  pump_run_count = excluded.pump_run_count,
  total_pump_seconds = excluded.total_pump_seconds,
  avg_temp = excluded.avg_temp,
  avg_humidity = excluded.avg_humidity,
  source = 'sample';

-- ---------------------------------------------------------------------------
-- 7) Pump activity log
-- ---------------------------------------------------------------------------
insert into public.pump_logs (
  id, device_id, action, mode, trigger_source, schedule_id, duration_seconds,
  estimated_water_liters, reason, triggered_by_name, water_level_at_event,
  temp_at_event, humidity_at_event, started_at, ended_at, created_at
)
values
  (
    'd0000000-0000-4000-8000-000000000001', 'ESP32-DEMO-01', 'ON', 'auto', 'schedule',
    'c0000000-0000-4000-8000-000000000001', 0, 0, 'Sample: Morning Mist started',
    'System', 72.4, 24.6, 71.2, now() - interval '26 hours', null, now() - interval '26 hours'
  ),
  (
    'd0000000-0000-4000-8000-000000000002', 'ESP32-DEMO-01', 'OFF', 'auto', 'schedule',
    'c0000000-0000-4000-8000-000000000001', 45, 1.8, 'Sample: Morning Mist completed (45s)',
    'System', 71.8, 25.1, 68.4, now() - interval '26 hours' + interval '45 seconds',
    now() - interval '26 hours' + interval '45 seconds', now() - interval '26 hours'
  ),
  (
    'd0000000-0000-4000-8000-000000000003', 'ESP32-DEMO-01', 'SKIPPED', 'auto', 'schedule',
    'c0000000-0000-4000-8000-000000000002', 0, 0,
    'Sample: skipped watering — humidity 88% is above the 85% threshold',
    'System', 70.5, 29.8, 88.0, now() - interval '8 hours', now() - interval '8 hours',
    now() - interval '8 hours'
  ),
  (
    'd0000000-0000-4000-8000-000000000004', 'ESP32-DEMO-01', 'ON', 'auto', 'schedule',
    'c0000000-0000-4000-8000-000000000002', 0, 0, 'Sample: Midday Boost started',
    'System', 69.9, 31.2, 60.5, now() - interval '2 hours', null, now() - interval '2 hours'
  ),
  (
    'd0000000-0000-4000-8000-000000000005', 'ESP32-DEMO-01', 'OFF', 'auto', 'schedule',
    'c0000000-0000-4000-8000-000000000002', 60, 2.4, 'Sample: Midday Boost completed (60s)',
    'System', 69.4, 30.6, 62.1, now() - interval '2 hours' + interval '60 seconds',
    now() - interval '2 hours' + interval '60 seconds', now() - interval '2 hours'
  )
on conflict (id) do update set
  device_id = excluded.device_id,
  action = excluded.action,
  mode = excluded.mode,
  trigger_source = excluded.trigger_source,
  schedule_id = excluded.schedule_id,
  duration_seconds = excluded.duration_seconds,
  estimated_water_liters = excluded.estimated_water_liters,
  reason = excluded.reason,
  triggered_by_name = excluded.triggered_by_name,
  water_level_at_event = excluded.water_level_at_event,
  temp_at_event = excluded.temp_at_event,
  humidity_at_event = excluded.humidity_at_event,
  started_at = excluded.started_at,
  ended_at = excluded.ended_at;

-- ---------------------------------------------------------------------------
-- 8) Notifications
-- ---------------------------------------------------------------------------
insert into public.notifications (
  id, type, severity, title, message, read, read_at, metadata, created_at
)
values
  (
    'e0000000-0000-4000-8000-000000000001', 'low_water', 'warning',
    'Water Tank Getting Low',
    'Tank level dropped to 34%. Consider refilling soon.',
    false, null, '{"waterLevel": 34}'::jsonb, now() - interval '6 hours'
  ),
  (
    'e0000000-0000-4000-8000-000000000002', 'high_temp', 'warning',
    'High Temperature Alert',
    'Temperature reached 31.6°C (max threshold 32°C). Adaptive watering extended the midday misting run.',
    false, null, '{"temperature": 31.6}'::jsonb, now() - interval '2 hours'
  ),
  (
    'e0000000-0000-4000-8000-000000000003', 'harvest', 'info',
    'Tray 2 Ready to Harvest Soon',
    'Fenugreek (Methi) on Tray 2 is almost ready. Expected harvest is within 24 hours.',
    false, null, '{"trayNumber": 2}'::jsonb, now() - interval '1 hour'
  ),
  (
    'e0000000-0000-4000-8000-000000000004', 'device', 'info',
    'Controller Online',
    'ESP32-DEMO-01 connected and reporting telemetry normally.',
    true, now() - interval '20 hours', '{"deviceId": "ESP32-DEMO-01"}'::jsonb, now() - interval '22 hours'
  )
on conflict (id) do update set
  type = excluded.type,
  severity = excluded.severity,
  title = excluded.title,
  message = excluded.message,
  read = excluded.read,
  read_at = excluded.read_at,
  metadata = excluded.metadata;

-- ---------------------------------------------------------------------------
-- 9) Contact messages
-- ---------------------------------------------------------------------------
insert into public.contact_messages (id, name, email, subject, message, read, created_at)
values
  (
    'f0000000-0000-4000-8000-000000000001', 'Ravi Kumar', 'ravi.demo@example.com',
    'Bulk order enquiry',
    'Hello, we run a small dairy farm near Erode and would like to know more about the Fodder Sense controller and tray kit.',
    false, now() - interval '1 day'
  ),
  (
    'f0000000-0000-4000-8000-000000000002', 'Priya Sharma', 'priya.demo@example.com',
    'Installation guidance',
    'Could you share the installation guide for the ESP32 controller and the water level sensor? Thanks!',
    true, now() - interval '3 days'
  )
on conflict (id) do update set
  name = excluded.name,
  email = excluded.email,
  subject = excluded.subject,
  message = excluded.message,
  read = excluded.read;

commit;
