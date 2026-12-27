# Fodder Sense — Supabase setup guide (production + demo data)

This guide takes you from an empty Supabase project to a live Fodder Sense deployment with
editable sample data.

---

## 1. Create the Supabase project

1. Go to <https://supabase.com/dashboard> → **New project**.
2. Pick an organization, a project name (e.g. `fodder-sense`), a strong **database password**
   (save it — this is the `<password>` in the connection strings below) and a region close to
   your users (e.g. **South Asia (Mumbai)** or **Southeast Asia (Singapore)**).
3. Wait ~2 minutes for the database to finish provisioning.

---

## 2. Copy the connection details

In the Supabase dashboard open **Connect** (top bar) or
**Project Settings → Database → Connection string**.

You need two URLs (same password, different ports):

| Use | Connection string |
| --- | ----------------- |
| **Vercel / serverless API** (`DATABASE_URL`) | **Transaction pooler** (Supavisor, port **6543**): `postgresql://postgres.<project-ref>:<password>@aws-0-<region>.pooler.supabase.com:6543/postgres` |
| **Local `npm run db:push` / psql** (optional) | **Session pooler** (port `5432`) or direct `postgresql://postgres:<password>@db.<project-ref>.supabase.co:5432/postgres` |

Notes:

- Replace `<password>` with your database password. If it contains special characters,
  URL-encode them (`@` → `%40`, `#` → `%23`, `/` → `%2F`, `:` → `%3A`).
- Your project ref is the 20-character id in the project URL
  (`https://supabase.com/dashboard/project/<project-ref>`).
- SSL is enabled automatically for any non-localhost host (`DB_SSL` can stay unset).

**This workspace targets project `ezakjpxjduqunisbavjv` (region `eu-west-1`):**

```ini
# Vercel DATABASE_URL / server/.env  (transaction pooler, port 6543)
DATABASE_URL=postgresql://postgres.ezakjpxjduqunisbavjv:<password>@aws-0-eu-west-1.pooler.supabase.com:6543/postgres

# Optional local/migration fallback (session pooler, port 5432)
DATABASE_URL=postgresql://postgres.ezakjpxjduqunisbavjv:<password>@aws-0-eu-west-1.pooler.supabase.com:5432/postgres
```

Reset the database password at
<https://supabase.com/dashboard/project/ezakjpxjduqunisbavjv/database/settings> if you don't have it.
Never paste the password into chat — put it directly into `server/.env` or the Vercel dashboard.

---

## 3. Create the tables and add sample data

### Option A — Supabase SQL Editor (no password needed in the repo)

Open <https://supabase.com/dashboard/project/ezakjpxjduqunisbavjv/sql/new>:

1. Paste the entire contents of [`schema.sql`](schema.sql) → **Run**.
   This creates all 11 tables, indexes, triggers and Row Level Security. No rows are inserted.
2. Paste the entire contents of [`seed.sql`](seed.sql) → **Run**.
   This inserts/refreshes the demo data (safe to run again at any time).

### Option B — from the repo (uses `DATABASE_URL` from `server/.env`)

1. In `server/.env`, replace `YOUR-DATABASE-PASSWORD` in `DATABASE_URL` with your real password
   (the file is git-ignored; this workspace already contains the project URL and a random local
   `JWT_SECRET`). Optionally set `ADMIN_EMAIL` and `ADMIN_PASSWORD` to create the first admin.
2. From the repo root run:

   ```powershell
   npm run db:setup          # schema + first-boot bootstrap + demo seed
   # or individually:
   npm run db:push           # schema.sql (+ first-boot admin/device)
   npm run db:seed           # seed.sql  (demo data)
   npm run db:clear-sample   # seed_clear.sql (remove demo data only)
   ```

   These scripts work against the pooler URL on port `6543` or `5432` and are safe to re-run.

Verify in **Table Editor**: you should see rows in `devices`, `sensor_readings`,
`growth_cycles`, `trays`, `schedules`, `water_usage`, `pump_logs`, `notifications` and
`contact_messages`.

> `seed.sql` does **not** touch `users`. Your admin account is created from the
> `ADMIN_EMAIL` / `ADMIN_PASSWORD` environment variables the first time the API starts
> against an empty `users` table.

### Supabase CLI (optional)

`supabase` is installed as a dev dependency (`npx supabase`) and `supabase/config.jsonc` was
generated with `npx supabase init`. To use linked CLI commands:

```powershell
npx supabase login                              # run in YOUR own terminal (opens browser)
npx supabase link --project-ref ezakjpxjduqunisbavjv
npx supabase db push --dry-run --remote         # preview
```

The schema currently lives in `supabase/schema.sql` (not a `migrations/` folder), so apply it with
Option A/B above unless you deliberately convert it to a migration.

---

## 4. Environment variables

### Vercel → Project → Settings → Environment Variables

| Variable | Value |
| --- | --- |
| `DATABASE_URL` | Transaction pooler URL from step 2 (port `6543`) |
| `JWT_SECRET` | Random string, **at least 32 characters**. Generate: `node -e "console.log(require('crypto').randomBytes(32).toString('hex'))"` |
| `ADMIN_NAME` | e.g. `Farm Admin` |
| `ADMIN_EMAIL` | Your admin login email |
| `ADMIN_PASSWORD` | Admin password (≥ 8 characters) — change it later in Profile |
| `CRON_SECRET` | Random string; Vercel Cron sends it as `Authorization: Bearer <CRON_SECRET>` |
| `DB_AUTO_MIGRATE` | `true` (default — apply `schema.sql` automatically if tables are missing) |
| `VITE_SUPABASE_URL` | `https://ezakjpxjduqunisbavjv.supabase.co` (build-time, safe for browser) |
| `VITE_SUPABASE_PUBLISHABLE_KEY` | `sb_publishable_Hi8l-egL12RPA-K0PNVgGw_qIEX097o` (publishable key only) |
| `WHATSAPP_ENABLED` | `true` (set `false` to pause WhatsApp alerts) |
| `WHATSAPP_PHONE` | Alert phone with country code, e.g. `+919003756453` |
| `WHATSAPP_API_KEY` | Free CallMeBot API key obtained from that phone (see README → Free WhatsApp alerts) |
| `VITE_WHATSAPP_ALERT_PHONE` | Optional `919003756453` — default recipient for the manual **Share on WhatsApp** button on Alerts |

Optional: `BOOTSTRAP_DEVICE_ID` + `BOOTSTRAP_DEVICE_API_KEY` (only used while `devices` is
empty — the demo device already fills it, so skip unless you want your own controller),
`SMTP_*` / `ALERT_EMAIL_TO` for email alerts, `SENSOR_READING_TTL_DAYS` (default 30),
`NOTIFICATION_TTL_DAYS` (default 90).

**Important**

- Do **not** set `VITE_API_URL` in Vercel — leave it unset/empty so the dashboard calls the
  same-origin `/api` routes.
- `DATABASE_URL` and `JWT_SECRET` are the two secrets the server cannot run without. `VITE_*`
  values are baked in at build time, so add them **before** redeploying.
- After adding/changing environment variables, **redeploy** (Deployments → ⋯ → Redeploy)
  so the serverless function (and any changed `VITE_*` values) is picked up.
- Build settings: Root Directory = repository root; do not override Install/Build/Output
  commands (they come from `vercel.json`).

### Local development (`server/.env` + `client/.env`)

Both files are already present in this workspace and git-ignored (`server/.env` was created from
`server/.env.example`, `client/.env` holds the two browser-safe `VITE_SUPABASE_*` values):

```ini
# server/.env — only the password placeholder needs your input
NODE_ENV=development
PORT=5050
CLIENT_URL=http://localhost:5173
DATABASE_URL=postgresql://postgres.ezakjpxjduqunisbavjv:<password>@aws-0-eu-west-1.pooler.supabase.com:6543/postgres
DB_AUTO_MIGRATE=true
JWT_SECRET=<random 64-char hex value already generated for local dev>
ADMIN_NAME=Farm Admin
ADMIN_EMAIL=
ADMIN_PASSWORD=
```

Fill `ADMIN_EMAIL` and `ADMIN_PASSWORD` if you want the first admin created while running locally
(only happens while the `users` table is empty), then run `npm run db:push` (or `npm run db:setup`).
The Vite dev proxy forwards `/api` to port 5050, so data edited in the dashboard goes through the
Express API to Supabase Postgres.

---

## 5. What the sample data includes

| Table | Demo rows |
| --- | --- |
| `settings` | Farm name `Fodder Sense Demo Farm` (only inserted if the row does not exist) |
| `devices` | `ESP32-DEMO-01` — online, API key `fodder-demo-device-key-2026` (only its SHA-256 hash is stored) |
| `sensor_readings` | ~150 readings: last 6 days hourly + last hour every 10 minutes (temperature, humidity, tank level) |
| `trays` + `growth_cycles` | Tray 1 Maize (active, growing) + a harvested cycle; Tray 2 Fenugreek (active, almost ready); both visually advancing because dates are relative to `now()` |
| `schedules` | Morning Mist 06:00 (45 s), Midday Boost 12:30 (60 s, Mon–Sat), Evening Mist 18:00 (45 s, fixed) |
| `water_usage` | 30 days of daily usage vs 50 L baseline |
| `pump_logs` | ON/OFF pairs + one SKIPPED (high humidity) |
| `notifications` | Low water warning, high temperature, harvest reminder, controller online |
| `contact_messages` | 2 sample contact form messages |

All demo rows use fixed ids, so:

- **Refresh / reset demo data:** re-run `seed.sql`.
- **Remove all demo data:** run [`seed_clear.sql`](seed_clear.sql) — it deletes only the demo
  rows (demo device, its readings/logs, the 3 schedules, 2 trays/cycles, sample water rows,
  sample notifications/contact messages) and leaves users/settings untouched.

---

## 6. Add / edit / remove data

### Option A — Supabase Table Editor (no SQL)

**Table Editor** → choose a table:

- **Add:** **Insert** → **Insert row** → fill columns → **Save**.
  - Timestamps default to `now()`; `id` defaults to `gen_random_uuid()`.
  - `sensor_readings` needs `device_id = 'ESP32-DEMO-01'` (or your registered device id),
    `temperature`, `humidity`, `water_level`.
- **Edit:** click any cell, type the new value, press Enter / **Save**.
- **Remove:** tick the row checkbox → **Delete** → confirm.

The dashboard picks changes up on its next poll (every 8 s; Water page every 20 s, Notifications
every 15 s) — no redeploy needed.

### Option B — SQL Editor examples

```sql
-- Add a reading for the demo controller
insert into public.sensor_readings (device_id, temperature, humidity, water_level)
values ('ESP32-DEMO-01', 28.4, 64, 71.5);

-- Edit a reading / tray / notification
update public.sensor_readings set temperature = 29.0 where id = '<reading-id>';
update public.trays set name = 'Tray 1 — Hybrid Maize', notes = 'Updated note' where tray_number = 1;
update public.notifications set read = true, read_at = now() where id = 'e0000000-0000-4000-8000-000000000001';

-- Add a watering schedule (days_of_week: 0=Sunday ... 6=Saturday)
insert into public.schedules (name, time, duration_seconds, days_of_week, enabled, adaptive_enabled)
values ('Night Mist', '22:00', 30, '{0,1,2,3,4,5,6}', true, true);

-- Add / update daily water usage
insert into public.water_usage (date, liters_used, baseline_liters, pump_run_count, total_pump_seconds)
values (current_date, 9.5, 50, 4, 300)
on conflict (date) do update set liters_used = excluded.liters_used, pump_run_count = excluded.pump_run_count;

-- Remove one notification / all read notifications
delete from public.notifications where id = 'e0000000-0000-4000-8000-000000000001';
delete from public.notifications where read = true;
```

### Option C — the app itself

- **Growth** page: edit tray name/seed/notes/sowing date, start a new cycle, record a harvest.
- **Automation** page: system switch, Auto/Manual mode, manual pump, add/edit/delete schedules.
- **Settings**: thresholds, water baseline/flow rate, farm details.
- **Notifications**: mark read / delete / clear.
- **Contact form** (`/about`): insert a message; admins can list/mark-read via API (`/api/contact`).
- **Users** (`/register`, admin only): create farmer/admin accounts, activate/deactivate.
- **Profile**: change name/password.

These website actions call the Express API (`/api/...`), which runs SQL against your Supabase
Postgres using `DATABASE_URL` (pooled connection). The browser never uses the publishable key to
write tables directly — RLS is enabled with no policies so only the API's database role can
read/write. That is why the server's `DATABASE_URL` must be configured for website CRUD to work.

---

## 7. Send live telemetry (optional)

The dashboard is REST-polling based — it refreshes every 8 s from your API. To make the demo
controller look live without hardware, run the included simulator:

```powershell
# Local API (server running on port 5050)
npm run simulate

# Against your Vercel deployment
$env:API_URL='https://<your-project>.vercel.app/api'
npm run simulate
```

The simulator posts a realistic reading for `ESP32-DEMO-01` every 5 seconds using
`fodder-demo-device-key-2026` (override with `DEVICE_API_KEY` / `SIMULATE_INTERVAL_MS`).

Or push one reading manually:

```powershell
curl.exe -X POST "https://<your-project>.vercel.app/api/device/readings" `
  -H "Content-Type: application/json" `
  -H "x-api-key: fodder-demo-device-key-2026" `
  -d "{\"temperature\":27.4,\"humidity\":66,\"waterLevel\":70,\"flowRateLpm\":0,\"pumpOn\":false,\"sensorStatus\":{\"dht22\":\"online\",\"waterLevel\":\"online\",\"pumpRelay\":\"online\"}}"
```

For your real ESP32, register a controller from the dashboard (or `POST /api/device/register`)
and put the returned API key into the firmware `config.h`.

---

## 8. About "realtime"

Fodder Sense does **not** depend on Supabase Realtime. The React dashboard polls the Express
API (`GET /api/sensors/latest` every 8 s, Notifications every 15 s, Water every 20 s), and the
API updates Postgres. That is why:

- you can edit/delete rows in Supabase and see the change on the dashboard within seconds, and
- `anon` / `authenticated` roles are blocked by RLS (no policies) — the browser never talks
  to Supabase directly.

`client/src/lib/supabase.js` exports a browser-safe `supabase-js` client built from
`VITE_SUPABASE_URL` + `VITE_SUPABASE_PUBLISHABLE_KEY`, ready for future Supabase features. It is
not used for table CRUD because the tables are RLS-locked; opening them to `anon` CRUD would let
anyone holding the public publishable key read or delete your farm data. If you specifically want
direct browser CRUD via `supabase-js`, the safe route is to migrate login to **Supabase Auth** and
add RLS policies for the `authenticated` role. WebSocket push updates via **Supabase Realtime**
(`postgres_changes`) would likewise need Auth + RLS (or a server-side broadcast channel). Tell me
if you want either and I can implement it.
