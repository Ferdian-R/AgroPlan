const fs = require('fs');
const path = require('path');
const { initializeApp, getApps, cert } = require('firebase-admin/app');
const { getMessaging } = require('firebase-admin/messaging');

let _initialized = false;
let _configured = false;
let _projectId = null;
let _initWarningLogged = false;
let _messagingOverride = null;

const PERMANENT_FID_ERROR_CODES = new Set([
  'messaging/registration-token-not-registered',
  'messaging/invalid-registration-token',
  'messaging/unregistered',
]);

/**
 * Menginisialisasi Firebase Admin SDK menggunakan Service Account dari environment.
 * Tidak menyimpan kredensial hardcoded di dalam repository.
 */
function initFirebaseAdmin() {
  if (_messagingOverride) {
    _initialized = true;
    _configured = true;
    return true;
  }

  if (_initialized) {
    return _configured;
  }

  _initialized = true;

  try {
    const existingApps = getApps();
    if (existingApps.length > 0) {
      _configured = true;
      _projectId = existingApps[0]?.options?.projectId || _projectId;
      return true;
    }

    if (process.env.FIREBASE_SERVICE_ACCOUNT_JSON) {
      const parsed = JSON.parse(process.env.FIREBASE_SERVICE_ACCOUNT_JSON);
      initializeApp({
        credential: cert(parsed),
        projectId: parsed.project_id,
      });
      _projectId = parsed.project_id || null;
      _configured = true;
      console.log('✅ Firebase Admin SDK aktif (via FIREBASE_SERVICE_ACCOUNT_JSON)');
      return true;
    }

    const saPath =
      process.env.FIREBASE_SERVICE_ACCOUNT_PATH ||
      process.env.GOOGLE_APPLICATION_CREDENTIALS;

    if (saPath) {
      const resolvedPath = path.isAbsolute(saPath)
        ? saPath
        : path.resolve(process.cwd(), saPath);

      if (fs.existsSync(resolvedPath)) {
        const raw = fs.readFileSync(resolvedPath, 'utf8');
        const serviceAccount = JSON.parse(raw);
        initializeApp({
          credential: cert(serviceAccount),
          projectId: serviceAccount.project_id,
        });
        _projectId = serviceAccount.project_id || null;
        _configured = true;
        console.log(`✅ Firebase Admin SDK aktif (via ${resolvedPath})`);
        return true;
      }
    }

    if (!_initWarningLogged) {
      _initWarningLogged = true;
      console.warn(
        '⚠️ Firebase Admin SDK belum dikonfigurasi. Set FIREBASE_SERVICE_ACCOUNT_PATH atau GOOGLE_APPLICATION_CREDENTIALS pada .env agar pengiriman FCM aktif.'
      );
    }
    _configured = false;
    return false;
  } catch (error) {
    console.error('❌ Gagal menginisialisasi Firebase Admin SDK:', error.message);
    _configured = false;
    return false;
  }
}

function isConfigured() {
  if (_messagingOverride) return true;
  if (!_initialized) {
    initFirebaseAdmin();
  }
  return _configured;
}

function getFcmStatus() {
  const configured = isConfigured();
  return {
    configured,
    initialized: _initialized,
    project_id: _projectId,
  };
}

function getMessagingClient() {
  if (_messagingOverride) return _messagingOverride;
  if (!isConfigured()) return null;
  return getMessaging();
}

/**
 * Mengubah seluruh nilai data payload menjadi string sesuai syarat FCM HTTP v1 API.
 */
function stringifyDataPayload(data = {}) {
  const result = {};
  for (const [key, value] of Object.entries(data)) {
    if (value !== undefined && value !== null) {
      result[key] = String(value);
    }
  }
  return result;
}

function isPermanentDeviceError(errorCode) {
  return Boolean(errorCode && PERMANENT_FID_ERROR_CODES.has(errorCode));
}

/**
 * Membangun payload FCM HTTP v1 (kombinasi notification + data message)
 * dengan target Firebase Installation ID (FID) sesuai firebase-admin v14+.
 */
function buildFidMessage({ fid, title, body, data = {} }) {
  return {
    fid,
    notification: {
      title,
      body,
    },
    data: stringifyDataPayload({
      click_action: 'FLUTTER_NOTIFICATION_CLICK',
      ...data,
    }),
    android: {
      priority: 'high',
      notification: {
        channelId: 'agroplan_fcm_channel',
        clickAction: 'FLUTTER_NOTIFICATION_CLICK',
        sound: 'default',
      },
    },
    apns: {
      payload: {
        aps: {
          sound: 'default',
        },
      },
    },
  };
}

/**
 * Mengirim push notification FCM ke satu perangkat berdasarkan Firebase Installation ID (FID).
 */
async function sendToFid({ fid, title, body, data = {} }) {
  if (!fid || typeof fid !== 'string' || !fid.trim()) {
    return {
      success: false,
      code: 'fcm/invalid-fid',
      error: 'Firebase Installation ID (FID) tidak valid.',
      permanentDeviceError: true,
    };
  }

  const messaging = getMessagingClient();
  if (!messaging) {
    return {
      success: false,
      code: 'fcm/not-configured',
      error:
        'Firebase Admin SDK belum dikonfigurasi. Lengkapi FIREBASE_SERVICE_ACCOUNT_PATH di backend/.env.',
      permanentDeviceError: false,
    };
  }

  const message = buildFidMessage({ fid: fid.trim(), title, body, data });

  try {
    const messageId = await messaging.send(message);
    return {
      success: true,
      messageId,
      fid: fid.trim(),
    };
  } catch (error) {
    const code = error?.code || error?.errorInfo?.code || 'fcm/send-failed';
    return {
      success: false,
      code,
      error: error?.message || 'Gagal mengirim pesan FCM.',
      permanentDeviceError: isPermanentDeviceError(code),
    };
  }
}

/**
 * Helper khusus pengujian unit/integrasi untuk menyuntikkan mock FCM messaging client.
 */
function setMessagingClientForTesting(mockClient) {
  _messagingOverride = mockClient;
  if (!mockClient) {
    _initialized = false;
    _configured = false;
  }
}

module.exports = {
  initFirebaseAdmin,
  isConfigured,
  getFcmStatus,
  buildFidMessage,
  stringifyDataPayload,
  isPermanentDeviceError,
  sendToFid,
  setMessagingClientForTesting,
};
