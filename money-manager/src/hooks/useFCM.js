import { useEffect } from 'react';
import { doc, setDoc, getDoc, deleteDoc } from 'firebase/firestore';
import { db } from '../firebase';

// ─── Service Account (FCM HTTP v1 API — free, no backend) ────────────────────
const SA_CLIENT_EMAIL = 'firebase-adminsdk-fbsvc@spiltapp-b3f9c.iam.gserviceaccount.com';
const SA_PROJECT_ID   = 'spiltapp-b3f9c';
const SA_PRIVATE_KEY  = `-----BEGIN PRIVATE KEY-----
MIIEvgIBADANBgkqhkiG9w0BAQEFAASCBKgwggSkAgEAAoIBAQDYhX2pDjUfctoW
qMlU6BnLo/lVPAa4drsRqrDHCFa6kI2zdl3sC0wFM+KSIXeRCdMZDA7xZZ/HIVxG
a8GEYEe7oaw+8pyg4p4kQx8s1SUDPmBrJRsmJrMshH4iYWc2XZBGlqI8TIiuqM9C
cWtDslouGdiTnZjBMMo3g9IhCObg/zzgv/q/PG6xuScY582qTIp2AqH1NRtsbJH1
oLmyGcDqGJddweOZdWNPMRWUl91gOZTr9gdO2P7uVJ9UqNyuaYoYiVxryKCQW1qL
2Z+yZ62VZKr+p16r6SVVap8xfWpEPRzCDp8GEQzRa0d2ONU0y7Hh4aBWWk+whaR4
O8IdXECzAgMBAAECggEAPFejqDA59NxE1GjQx1VyDvNRYwQ6GUGZq/hGkQmNZiww
GZJE5apWUuLdY31pPaYfy0y1g2gfidcNyOByC6rrguqxPs/Nf/b4PMHqF8wFJyzE
oUezk8PYTnFUV8+OfLPBqDKF30kzFH4eWPWT/8deY5e3aJhUwI6Q5LzbnHJHKe/k
yk7xKeVDXyHZ60vgZaHS8Lq7cSRnPvu3SJTDuM5J1kELqIi43AMWbK8iQZncPZTf
uu3PdIVyymrEVTybw+6sl8v01VvZ6/cr9kFoIPWUuhdVSyARkkQoVcdRnmLBx6e3
7UJwKoBZR7S54SpPV1gtzutHhXLQlyJD1TDNTObQ5QKBgQD3h8yVS39hn+CCvjBw
PS52mHbrw+ntkeE20TVYreK2bU+U3MAzWmvbfT+1Ym4BVMY3zCYnsqOpnWGTU5BV
npijmYjU7x1ejklaXUuLpzqMWQHE4HgwekEHTbVsh1cERZxRDATrar8IYQuzV+7K
/xoKZ8FCfICrWzcZPMBM6nHI/QKBgQDf7hLSNquwK+Da1WAcay/piuV9jfp2Bmba
m+aAJUWvmvwg2RftP6z7aIv52I5Q+ehd/TD3Ot3jcWc7Lta1CqNKhgfQ3V1UnDhH
twFQiirtOeP9gvond+5YKAxU2PHtHNVK4YSq042scbDX+sT0lJrTmxr/zHW9kC8k
EsNcgaL3bwKBgAFUWWTz4ttDYJFTNC9mJLm+V+UsSDVeczc4KHExfeY88BB8nwun
kKy9H3p57N1U9zuVfR75dqeSkNOZv0y2bVtzl6iNIDtByGMT3TQC0e2vDLNiAUNB
ZNgFMtRCZdVACnbk+aHKEPyaiNWNw1qTxDAKHp+cy5QgCUu5Z88B81qBAoGBAJ3o
3d7dbK78EkFfLLp9n7jaGME0SMXH9+n6/E2revu9mER1sti8CXj0nZjfbGSQBpuY
+1msamKESt7CReg/Cy13XLWeFL2guFNiKwwnkuPc6fiQz2TbvvjtrNx8bAXgSkzW
wV5Rdtt/BM0ZaqBq1s+X1i9CeFjn/0Y58Qgf5tMDAoGBAMVwDKVSJEydyPMLqjDT
LSaiJ1RR3RFpEeoID+M8Qfza3zm1bkIw1AP8vQG5uyzjMSrmMwUPY6KmFhNLnlSu
VOHuWZfciOrMYYLNIA7NKNeWOcqO0lJOn0XTVvqyXKeEfFflxUDJzMhsndCyBsdW
ZeMcdfFBjRsqD2HXcP8D8RQm
-----END PRIVATE KEY-----`;

// ─── Token cache (OAuth2 tokens are valid for 1 hour) ────────────────────────
let _cachedToken = null;
let _tokenExpiry = 0;

// Convert PEM private key to ArrayBuffer for Web Crypto API
function pemToArrayBuffer(pem) {
  const b64 = pem
    .replace(/-----BEGIN PRIVATE KEY-----/, '')
    .replace(/-----END PRIVATE KEY-----/, '')
    .replace(/\s+/g, '');
  const binary = atob(b64);
  const buf = new ArrayBuffer(binary.length);
  const view = new Uint8Array(buf);
  for (let i = 0; i < binary.length; i++) view[i] = binary.charCodeAt(i);
  return buf;
}

// Base64URL encode — no padding
function b64url(input) {
  let str;
  if (input instanceof ArrayBuffer) {
    str = Array.from(new Uint8Array(input)).map(b => String.fromCharCode(b)).join('');
  } else {
    str = typeof input === 'string' ? input : JSON.stringify(input);
  }
  return btoa(str).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

// Generate OAuth2 access token by signing a JWT with the service account key
async function getAccessToken() {
  const now = Math.floor(Date.now() / 1000);
  // Return cached token if still valid (with 60s buffer)
  if (_cachedToken && now < _tokenExpiry - 60) return _cachedToken;

  const header  = b64url(JSON.stringify({ alg: 'RS256', typ: 'JWT' }));
  const payload = b64url(JSON.stringify({
    iss: SA_CLIENT_EMAIL,
    scope: 'https://www.googleapis.com/auth/firebase.messaging',
    aud: 'https://oauth2.googleapis.com/token',
    iat: now,
    exp: now + 3600,
  }));
  const sigInput = `${header}.${payload}`;

  const cryptoKey = await crypto.subtle.importKey(
    'pkcs8',
    pemToArrayBuffer(SA_PRIVATE_KEY),
    { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
    false,
    ['sign'],
  );

  const signature = await crypto.subtle.sign(
    'RSASSA-PKCS1-v1_5',
    cryptoKey,
    new TextEncoder().encode(sigInput),
  );

  const jwt = `${sigInput}.${b64url(signature)}`;

  const res = await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: `grant_type=urn%3Aietf%3Aparams%3Aoauth%3Agrant-type%3Ajwt-bearer&assertion=${jwt}`,
  });
  const data = await res.json();
  _cachedToken = data.access_token;
  _tokenExpiry = now + (data.expires_in || 3600);
  return _cachedToken;
}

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
