import { useEffect } from 'react';
import { doc, setDoc, getDoc, deleteDoc } from 'firebase/firestore';
import { db } from '../firebase';

// ─── Firestore token management ──────────────────────────────────────────────

export const saveFCMToken = async (uid, token) => {
  if (!uid || !token) return;
  await setDoc(doc(db, 'users', uid, 'tokens', 'fcm'), {
    token,
    updatedAt: new Date().toISOString(),
    platform: 'android',
  });
};

export const getFCMToken = async (uid) => {
  if (!uid) return null;
  const snap = await getDoc(doc(db, 'users', uid, 'tokens', 'fcm'));
  return snap.exists() ? snap.data().token : null;
};

export const deleteFCMToken = async (uid) => {
  if (!uid) return;
  try {
    await deleteDoc(doc(db, 'users', uid, 'tokens', 'fcm'));
    console.log('[FCM] Token deleted on logout');
  } catch (e) {
    console.error('[FCM] Error deleting token:', e);
  }
};

// ─── Send notification via FCM HTTP v1 API ───────────────────────────────────

export const sendPushNotification = async ({ toUid, title, body, data = {} }) => {
  console.log('[FCM] sendPushNotification called', { toUid, title, body, data });

  const token = await getFCMToken(toUid);
  if (!token) {
    console.warn('[FCM] No token found for uid:', toUid);
    return;
  }

  const friendUid = data.friendUid || '';
  const notifType = data.notifType || 'message';
  const amount    = data.amount    || '';
  const chatId    = data.chatId    || '';
  const splitId   = data.splitId   || '';
  const msgId     = data.msgId     || '';
  const senderUid = data.senderUid || '';
  const requestId = data.requestId || '';

  // In Flutter WebView: delegate to Dart (no CORS restrictions in native HTTP)
  // Format: sendNotification|<token>|<title>|<body>|<friendUid>|<notifType>|<amount>|<chatId>|<splitId>|<msgId>|<senderUid>|<toUid>|<requestId>
  if (typeof window.Android !== 'undefined') {
    window.Android.postMessage(
      `sendNotification|${token}|${title}|${body || ''}|${friendUid}|${notifType}|${amount}|${chatId}|${splitId}|${msgId}|${senderUid}|${toUid}|${requestId}`
    );
    console.log('[FCM] ✅ Delegated to Flutter native');
    return;
  }

  // Browser fallback: CORS will likely block this — for browser testing use Netlify/backend
  console.warn('[FCM] Not in WebView — FCM call not supported in browser without backend');
};

// ─── React hook — registers Flutter bridge callbacks ─────────────────────────

const useFCM = (uid) => {
  useEffect(() => {
    if (!uid) return;

    window.onFCMToken = (token) => {
      saveFCMToken(uid, token);
    };

    window.onFCMOpen = (friendUid) => {
      window.dispatchEvent(new CustomEvent('openChat', { detail: { friendUid } }));
    };

    // Called by Flutter when user taps an action button on a notification.
    // Dispatches a custom event that App.js can listen to.
    window.onNotificationAction = (dataJson) => {
      try {
        const { action, friendUid } = JSON.parse(dataJson);
        window.dispatchEvent(new CustomEvent('notificationAction', { detail: { action, friendUid } }));
      } catch (e) {
        console.error('[FCM] onNotificationAction parse error', e);
      }
    };

    // Called by Flutter when a foreground FCM message arrives (data payload).
    // Re-enable Firestore network so all onSnapshot listeners immediately
    // flush the local cache and pull fresh data from the server.
    window.onFCMData = async (dataJson) => {
      try {
        const { enableNetwork } = await import('firebase/firestore');
        const { db: firestoreDb } = await import('../firebase');
        await enableNetwork(firestoreDb);
      } catch (_) {}
    };

    // Ask Flutter to re-send the current FCM token so it gets saved under this uid.
    // This is needed after logout + re-login since Flutter only sends the token once at startup.
    if (typeof window.Android !== 'undefined') {
      window.Android.postMessage('requestFCMToken');
    }

    return () => {
      window.onFCMToken = null;
      window.onFCMOpen = null;
      window.onFCMData = null;
    };
  }, [uid]);
};

export default useFCM;
