'use strict';

const env = require('../config/env');
const logger = require('../utils/logger');

const REQUEST_TIMEOUT_MS = 8000;

/**
 * Accepts +<country code><number> and strips common separators.
 * Returns E.164-ish "+<digits>" or '' when the number is not usable.
 */
function normalizePhone(raw) {
  const cleaned = String(raw || '')
    .trim()
    .replace(/[\s\-().]/g, '');
  if (!/^\+?[1-9]\d{7,14}$/.test(cleaned)) return '';
  return `+${cleaned.replace(/^\+/, '')}`;
}

function maskPhone(phone) {
  if (!phone) return '';
  if (phone.length <= 6) return phone;
  return `${phone.slice(0, 3)}****${phone.slice(-3)}`;
}

/** Returns non-secret status for the dashboard settings page. */
function getStatus() {
  const phone = normalizePhone(env.whatsapp.phone);
  const hasKey = Boolean((env.whatsapp.apiKey || '').trim());
  return {
    enabled: Boolean(env.whatsapp.enabled),
    configured: Boolean(env.whatsapp.enabled && phone && hasKey),
    phone: maskPhone(phone),
  };
}

function isConfigured() {
  return getStatus().configured;
}

/** Warning/critical alerts only — info notifications never leave the app. */
function formatAlertMessage({ title, message, severity = 'warning' } = {}) {
  const critical = severity === 'critical';
  const lines = [`${critical ? '🚨' : '⚠️'} *Fodder Sense ${critical ? 'CRITICAL' : 'WARNING'} ALERT*`];
  if (title) lines.push(`*${String(title).trim().slice(0, 120)}*`);
  if (message) lines.push(String(message).trim().slice(0, 700));
  return lines.join('\n').slice(0, 1000);
}

function sanitizeError(message, apiKey) {
  let text = String(message || 'Request failed');
  if (apiKey) text = text.split(apiKey).join('***');
  return text.slice(0, 200);
}

/**
 * Sends one WhatsApp text through CallMeBot's free personal-use API.
 * Never throws and never logs the API key — alert delivery must not break
 * sensor ingestion.
 */
async function sendWhatsAppText(text) {
  const status = getStatus();
  if (!status.configured) {
    return { sent: false, reason: 'not_configured', phone: '' };
  }

  const phone = normalizePhone(env.whatsapp.phone);
  const apiKey = (env.whatsapp.apiKey || '').trim();

  let endpoint;
  try {
    endpoint = new URL(env.whatsapp.apiUrl || 'https://api.callmebot.com/whatsapp.php');
  } catch (_err) {
    logger.warn('Alert WhatsApp skipped: invalid WHATSAPP_API_URL');
    return { sent: false, reason: 'invalid_config', phone: maskPhone(phone) };
  }
  endpoint.searchParams.set('phone', phone);
  endpoint.searchParams.set('text', text);
  endpoint.searchParams.set('apikey', apiKey);

  try {
    const response = await fetch(endpoint, {
      method: 'GET',
      signal: AbortSignal.timeout(REQUEST_TIMEOUT_MS),
    });
    const body = (await response.text().catch(() => '')).slice(0, 500);
    const lower = body.toLowerCase();
    // CallMeBot sometimes reports problems (quota, opt-in missing) with HTTP 200.
    const errorHint = /(error|not allowed|not registered|invalid|limit|denied|blocked|missing)/.test(lower);
    if (!response.ok || errorHint) {
      const snippet =
        body.replace(/\s+/g, ' ').trim().slice(0, 160) || `HTTP ${response.status}`;
      logger.warn('Alert WhatsApp failed', {
        status: response.status,
        phone: maskPhone(phone),
        reason: snippet,
      });
      return { sent: false, reason: 'provider_error', error: snippet, phone: maskPhone(phone) };
    }
    logger.info('Alert WhatsApp sent', { phone: maskPhone(phone) });
    return { sent: true, phone: maskPhone(phone) };
  } catch (err) {
    const error = sanitizeError(err?.message, apiKey);
    logger.warn('Alert WhatsApp failed', { phone: maskPhone(phone), error });
    return { sent: false, reason: 'network_error', error, phone: maskPhone(phone) };
  }
}

/**
 * Sends warning/critical farm alerts. Resolves to true only when the message
 * was accepted by the provider.
 */
async function sendAlertWhatsApp({ title, message, severity = 'warning' }) {
  if (severity === 'info' || !isConfigured()) return false;
  const result = await sendWhatsAppText(formatAlertMessage({ title, message, severity }));
  return Boolean(result.sent);
}

/** Sends a test message (used by the admin-only settings endpoint). */
async function sendTest() {
  return sendWhatsAppText(
    '✅ *Fodder Sense*\nWhatsApp alerts are working! Warning and critical farm alerts will arrive here.'
  );
}

module.exports = {
  isConfigured,
  getStatus,
  normalizePhone,
  formatAlertMessage,
  sendWhatsAppText,
  sendAlertWhatsApp,
  sendTest,
};
