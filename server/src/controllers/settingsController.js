'use strict';

const { getSettings, updateSettings } = require('../services/settingsService');
const automationService = require('../services/automationService');
const waterService = require('../services/waterService');
const emailService = require('../services/emailService');
const whatsappService = require('../services/whatsappService');
const ApiError = require('../utils/ApiError');
const asyncHandler = require('../utils/asyncHandler');

const getSettingsHandler = asyncHandler(async (_req, res) => {
  const settings = await getSettings();
  res.json({
    success: true,
    data: {
      settings,
      emailConfigured: emailService.isConfigured(),
      whatsapp: whatsappService.getStatus(),
    },
  });
});

const updateSettingsHandler = asyncHandler(async (req, res) => {
  const previous = await getSettings();
  const body = req.body;

  // Merge nested objects instead of replacing them, so partial updates are safe.
  const mergedThresholds = { ...previous.thresholds, ...(body.thresholds || {}) };
  const mergedWaterConfig = { ...previous.waterConfig, ...(body.waterConfig || {}) };
  const mergedAlerts = { ...previous.alerts, ...(body.alerts || {}) };

  if (mergedThresholds.minWaterLevel >= mergedThresholds.warningWaterLevel) {
    throw ApiError.badRequest('Minimum water level must be lower than the warning level');
  }
  if (mergedThresholds.minTemp >= mergedThresholds.maxTemp) {
    throw ApiError.badRequest('Minimum temperature must be lower than the maximum temperature');
  }
  if (mergedWaterConfig.traditionalBaselineLitersPerDay < 1) {
    throw ApiError.badRequest('Traditional baseline must be at least 1 litre per day');
  }

  const patch = {
    ...(body.farmName !== undefined ? { farmName: body.farmName } : {}),
    ...(body.farmLocation !== undefined ? { farmLocation: body.farmLocation } : {}),
    ...(body.systemEnabled !== undefined ? { systemEnabled: body.systemEnabled } : {}),
    ...(body.pumpMode !== undefined ? { pumpMode: body.pumpMode } : {}),
    thresholds: mergedThresholds,
    waterConfig: mergedWaterConfig,
    alerts: mergedAlerts,
  };

  const updated = await updateSettings(patch, req.user.id);

  // Turning the master switch off must never leave the pump running.
  if (body.systemEnabled === false && previous.systemEnabled) {
    const device = await automationService.getPrimaryDevice();
    if (device?.currentPumpState?.isOn) {
      await automationService.stopPump({
        device,
        mode: 'safety',
        triggerSource: 'system_off',
        reason: `System turned OFF by ${req.user.name}`,
        user: req.user,
      });
    }
  }

  // Keep historical savings consistent when the baseline changes.
  const newBaseline = mergedWaterConfig.traditionalBaselineLitersPerDay;
  if (
    body.waterConfig?.traditionalBaselineLitersPerDay !== undefined &&
    newBaseline !== previous.waterConfig.traditionalBaselineLitersPerDay
  ) {
    await waterService.recalculateBaselines(newBaseline);
  }

  res.json({
    success: true,
    data: {
      settings: updated,
      emailConfigured: emailService.isConfigured(),
      whatsapp: whatsappService.getStatus(),
    },
    message: 'Settings saved',
  });
});

/** Admin-only: sends a free CallMeBot test message to the configured number. */
const sendWhatsAppTestHandler = asyncHandler(async (_req, res) => {
  const result = await whatsappService.sendTest();
  if (!result.sent) {
    if (result.reason === 'not_configured') {
      throw ApiError.badRequest(
        'WhatsApp alerts are not configured. Set WHATSAPP_PHONE and WHATSAPP_API_KEY, then redeploy.'
      );
    }
    throw new ApiError(
      502,
      `WhatsApp test failed${result.error ? `: ${result.error}` : ' (provider error)'}`
    );
  }
  res.json({
    success: true,
    data: { phone: result.phone },
    message: `Test WhatsApp message sent to ${result.phone}`,
  });
});

module.exports = { getSettingsHandler, updateSettingsHandler, sendWhatsAppTestHandler };
