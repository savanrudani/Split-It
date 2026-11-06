const { onDocumentCreated } = require('firebase-functions/v2/firestore');
const { initializeApp } = require('firebase-admin/app');
const { getFirestore } = require('firebase-admin/firestore');
const { getMessaging } = require('firebase-admin/messaging');

initializeApp();

/**
 * Triggered when a new message is created in any chat.
 * Path: chats/{chatId}/messages/{msgId}
 *
 * Sends an FCM notification to the recipient's device token.
 * The Flutter app never holds admin credentials — all FCM dispatch
 * happens here on the server using Google's auto-managed service account.
 */
exports.onNewMessage = onDocumentCreated(
  'chats/{chatId}/messages/{msgId}',
  async (event) => {
    const data = event.data?.data();
    if (!data) return;

    const { senderUid, senderName, type, text, amount } = data;
    if (!senderUid) return;

    // Derive recipient UID from chatId (format: uid1_uid2, sorted)
    const chatId = event.params.chatId;
    const msgId = event.params.msgId;
    const [uid1, uid2] = chatId.split('_');
    const recipientUid = uid1 === senderUid ? uid2 : uid1;
    if (!recipientUid) return;

    const db = getFirestore();

    // Wait 3 seconds, then verify the message still exists (wasn't deleted immediately)
    await new Promise((resolve) => setTimeout(resolve, 3000));
    const msgSnap = await db.doc(`chats/${chatId}/messages/${msgId}`).get();
    if (!msgSnap.exists) return; // message was deleted — skip notification

    // Also skip if message was soft-deleted for the recipient
    const msgData = msgSnap.data();
    const deletedFor = msgData?.deletedFor || [];
    if (deletedFor.includes(recipientUid)) return;

    // Get recipient's FCM token
    const tokenSnap = await db.doc(`users/${recipientUid}/tokens/fcm`).get();
    if (!tokenSnap.exists) return;
    const token = tokenSnap.data()?.token;
    if (!token) return;

    // Build notification body based on message type
    let body;
    switch (type) {
      case 'text':           body = text || 'New message'; break;
      case 'split':          body = '\uD83E\uDDFE Created a split'; break;
      case 'pendingPayment': body = '\uD83D\uDCB3 Sent a payment'; break;
      case 'payment':        body = '\u2705 Payment confirmed'; break;
      case 'moneyRequest':   body = amount ? `\uD83D\uDCE9 Requested \u20B9${amount}` : '\uD83D\uDCE9 Requested money'; break;
      case 'paymentRequest': body = '\uD83D\uDD14 Payment reminder'; break;
      default:               body = text || 'New message';
    }

    try {
      await getMessaging().send({
        token,
        notification: { title: senderName || 'SplitIt', body },
        data: {
          friendUid: senderUid,
          recipientUid: recipientUid,
        },
        android: {
          priority: 'high',
          notification: { channelId: 'messages', sound: 'default' },
        },
      });
    } catch (e) {
      // Token may be stale — log and continue
      console.error('FCM send failed:', e.message);
    }
  }
);
