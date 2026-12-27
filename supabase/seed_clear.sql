-- ============================================================================
-- Fodder Sense — REMOVE ALL SAMPLE DATA created by supabase/seed.sql
-- ============================================================================
-- Run in Supabase Dashboard -> SQL Editor.
-- Users / admin accounts are NOT touched.
-- ============================================================================

begin;

-- Pump log + schedules (sample ids + demo controller)
delete from public.pump_logs
where device_id = 'ESP32-DEMO-01'
   or id in (
     'd0000000-0000-4000-8000-000000000001',
     'd0000000-0000-4000-8000-000000000002',
     'd0000000-0000-4000-8000-000000000003',
     'd0000000-0000-4000-8000-000000000004',
     'd0000000-0000-4000-8000-000000000005'
   );

delete from public.schedules
where id in (
  'c0000000-0000-4000-8000-000000000001',
  'c0000000-0000-4000-8000-000000000002',
  'c0000000-0000-4000-8000-000000000003'
);

-- Sensor telemetry of the demo controller
delete from public.sensor_readings where device_id = 'ESP32-DEMO-01';

-- Demo trays + growth cycles
update public.trays
   set current_cycle_id = null
 where id in (
   'b0000000-0000-4000-8000-000000000001',
   'b0000000-0000-4000-8000-000000000002'
 );

delete from public.trays
where id in (
  'b0000000-0000-4000-8000-000000000001',
  'b0000000-0000-4000-8000-000000000002'
);

delete from public.growth_cycles
where id in (
  'a0000000-0000-4000-8000-000000000001',
  'a0000000-0000-4000-8000-000000000002',
  'a0000000-0000-4000-8000-000000000003'
);

-- Water usage rows inserted by the seed (source = 'sample')
delete from public.water_usage where source = 'sample';

-- Notifications + contact messages
delete from public.notifications
where id in (
  'e0000000-0000-4000-8000-000000000001',
  'e0000000-0000-4000-8000-000000000002',
  'e0000000-0000-4000-8000-000000000003',
  'e0000000-0000-4000-8000-000000000004'
);

delete from public.contact_messages
where id in (
  'f0000000-0000-4000-8000-000000000001',
  'f0000000-0000-4000-8000-000000000002'
);

-- Demo controller
delete from public.devices where device_id = 'ESP32-DEMO-01';

-- Restore the default farm name only if it still has the demo value
update public.settings
   set farm_name = 'Fodder Sense Indoor Farm',
       farm_location = 'Coimbatore, Tamil Nadu'
 where key = 'global'
   and farm_name = 'Fodder Sense Demo Farm';

commit;
