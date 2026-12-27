'use strict';

/**
 * Applies supabase/seed.sql (demo data) or supabase/seed_clear.sql
 * (removes only demo data) to DATABASE_URL.
 *
 * Usage (from repo root or server/):
 *   npm run db:seed           # add / refresh demo data
 *   npm run db:clear-sample   # remove demo data (users + settings kept)
 *
 * Reads DATABASE_URL from server/.env (or the process environment).
 * Works against Supabase's pooler on port 6543/5432 or a local Postgres.
 */

const fs = require('fs');
const path = require('path');
const dotenv = require('dotenv');
const { Client } = require('pg');

dotenv.config({ path: path.resolve(__dirname, '../.env') });

const clear = process.argv.includes('--clear');
const fileName = clear ? 'seed_clear.sql' : 'seed.sql';
const sqlPath = path.resolve(__dirname, '../../supabase', fileName);

const databaseUrl = (
  process.env.DATABASE_URL ||
  process.env.POSTGRES_URL ||
  process.env.SUPABASE_DB_URL ||
  ''
).trim();

function fail(message) {
  console.error(`\n[db:${clear ? 'clear-sample' : 'seed'}] ${message}\n`);
  process.exit(1);
}

if (!databaseUrl) {
  fail('DATABASE_URL is not set. Add it to server/.env (see supabase/SETUP.md).');
}

let hostname = '';
try {
  hostname = new URL(databaseUrl).hostname;
} catch (_err) {
  fail('DATABASE_URL is not a valid postgres:// connection string.');
}

if (!fs.existsSync(sqlPath)) {
  fail(`SQL file not found: ${sqlPath}`);
}

const isLocalHost = /^(localhost|127\.0\.0\.1|::1|\[::1\])$/.test(hostname);
const ssl = isLocalHost ? false : { rejectUnauthorized: false };

async function tableCounts(client) {
  const tables = [
    'users',
    'settings',
    'devices',
    'sensor_readings',
    'trays',
    'growth_cycles',
    'schedules',
    'water_usage',
    'pump_logs',
    'notifications',
    'contact_messages',
  ];
  for (const table of tables) {
    const result = await client.query(`select count(*)::int as n from public.${table}`);
    console.log(`  ${table.padEnd(18)} ${String(result.rows[0].n).padStart(5)} rows`);
  }
}

(async () => {
  const client = new Client({ connectionString: databaseUrl, ssl });
  await client.connect();
  try {
    const sql = fs.readFileSync(sqlPath, 'utf8');
    console.log(`\n[db:${clear ? 'clear-sample' : 'seed'}] Applying supabase/${fileName} ...`);
    await client.query(sql);
    console.log(
      clear
        ? '[db:clear-sample] Demo rows removed (users and farm settings kept).'
        : '[db:seed] Demo data applied. Re-run any time to refresh it in place.'
    );
    console.log('\nCurrent row counts:');
    await tableCounts(client);
    console.log('');
  } finally {
    await client.end();
  }
})().catch((err) => {
  const hint =
    /password authentication failed/i.test(err.message)
      ? ' Check the database password in DATABASE_URL (URL-encode special characters).'
      : /does not exist/i.test(err.message) && /relation/i.test(err.message)
        ? ' Run `npm run db:push` first to create the tables (schema.sql).'
        : '';
  fail(`${err.message}${hint}`);
});
