'use strict';

/**
 * Demo telemetry simulator for Fodder Sense.
 *
 * Pushes realistic readings for the demo controller created by
 * `supabase/seed.sql` (device ESP32-DEMO-01) so the dashboard looks live:
 *
 *   npm run simulate                              # local API on port 5050
 *   $env:API_URL='https://your-project.vercel.app/api'; npm run simulate
 *
 * Optional env:
 *   DEVICE_API_KEY         default: fodder-demo-device-key-2026
 *   SIMULATE_INTERVAL_MS   default: 5000
 */

const path = require('path');
require('dotenv').config({ path: path.resolve(__dirname, '../.env') });

const API_URL = (
  process.env.API_URL || `http://127.0.0.1:${process.env.PORT || 5050}/api`
).replace(/\/+$/, '');
const API_KEY = process.env.DEVICE_API_KEY || 'fodder-demo-device-key-2026';
const INTERVAL_MS = Math.max(1000, Number(process.env.SIMULATE_INTERVAL_MS) || 5000);

const state = { temperature: 27.2, humidity: 66, waterLevel: 74 };

function drift(value, step, min, max) {
  const next = value + (Math.random() * 2 - 1) * step;
  return Math.min(max, Math.max(min, Number(next.toFixed(1))));
}

function nextReading() {
  state.temperature = drift(state.temperature, 0.6, 22, 31.5);
  state.humidity = drift(state.humidity, 2.5, 50, 84);
  state.waterLevel = drift(state.waterLevel, 0.8, 40, 92);
  if (state.waterLevel < 45) state.waterLevel = 88; // simulated tank refill

  const tankHeightCm = 42;
  return {
    temperature: state.temperature,
    humidity: state.humidity,
    waterLevel: state.waterLevel,
    waterLevelCm: Number((tankHeightCm * (1 - state.waterLevel / 100)).toFixed(1)),
    flowRateLpm: 0,
    pumpOn: false,
    sensorStatus: { dht22: 'online', waterLevel: 'online', pumpRelay: 'online' },
    rssi: -55 - Math.round(Math.random() * 10),
  };
}

async function main() {
  console.log(`Simulating ESP32-DEMO-01 -> ${API_URL}/device/readings every ${INTERVAL_MS} ms`);
  console.log('Press Ctrl+C to stop.');

  process.on('SIGINT', () => {
    console.log('\nSimulator stopped.');
    process.exit(0);
  });

  for (;;) {
    const payload = nextReading();
    try {
      const res = await fetch(`${API_URL}/device/readings`, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'x-api-key': API_KEY,
        },
        body: JSON.stringify(payload),
      });
      const body = await res.json().catch(() => ({}));
      const time = new Date().toLocaleTimeString();
      if (res.ok) {
        console.log(
          `[${time}] ${payload.temperature}°C  ${payload.humidity}% RH  tank ${payload.waterLevel}%  overall=${body?.data?.overallStatus || 'ok'}`
        );
      } else {
        console.error(`[${time}] HTTP ${res.status}: ${body?.message || 'request failed'}`);
        if (res.status === 401) {
          console.error(
            'Check DEVICE_API_KEY — the default matches the demo controller from supabase/seed.sql.'
          );
          process.exitCode = 1;
          return;
        }
      }
    } catch (err) {
      console.error(`[${new Date().toLocaleTimeString()}] ${err.message}`);
    }
    await new Promise((resolve) => setTimeout(resolve, INTERVAL_MS));
  }
}

main();
