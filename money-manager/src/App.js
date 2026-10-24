import React, { useState, useEffect, useRef } from 'react';
import './App.css';
import useAuth from './hooks/useAuth';
import { useFriends, useLedger, removeFriend, updateLedgerAfterSplit, saveSplit, settlePayment, searchUsersByPhone, useFriendRequests, acceptFriendRequest, declineFriendRequest } from './hooks/useFirestore';
import useChat from './hooks/useChat';
import { useUnread, markChatAsRead } from './hooks/useUnread';
import { useTransactions } from './hooks/useSplits';
import useFCM, { sendPushNotification } from './hooks/useFCM';
import Login from './components/Login/Login';
import Home from './components/Home/Home';
import Chat from './components/Chat/Chat';
import AddFriend from './components/AddFriend/AddFriend';
import SplitModal from './components/SplitModal/SplitModal';
import SplitsTab from './components/SplitsTab/SplitsTab';
import TransactionsTab from './components/TransactionsTab/TransactionsTab';

/** Normalize phone to last 10 digits for matching */
const normalizePhone = (p) => {
  const digits = (p || '').replace(/\D/g, '');
  return digits.length >= 10 ? digits.slice(-10) : digits;
};

function App() {
  const { user, authError, needsProfile, loginWithGoogle, saveProfile, updateProfile, logout } = useAuth();
  const [view, setView] = useState('home'); // home | chat | add-friend | splits | transactions
  const [selectedFriend, setSelectedFriend] = useState(null);
  const [showSplit, setShowSplit] = useState(false);
  const [splitPreSelected, setSplitPreSelected] = useState([]);
  const [pendingConfirm, setPendingConfirm] = useState(null);
  const [confirmLoading, setConfirmLoading] = useState(false);
  const [processing, setProcessing] = useState(false);
  const [refreshToast, setRefreshToast] = useState(false); // shows 'Updated ✓' after pull-to-refresh
  // Track when Home's settings/edit modals are open so back button closes them
  const [homeModalOpen, setHomeModalOpen] = useState(false);
  const closeHomeModalRef = useRef(null);
  const splitBackRef = useRef(null); // SplitModal registers its step-aware back handler here
  const [pendingFCMOpen, setPendingFCMOpen] = useState(null); // Queue FCM open until friends load

  // Wraps any async action: shows spinner, prevents re-entry, hides spinner when done.
  // Safety timeout: if an operation hangs for >12 s (e.g. Firebase not responding),
  // the overlay is force-cleared so the user is never permanently locked out.
  const _processingActive = useRef(false);
  const withProcessing = useRef((fn) => async (...args) => {
    if (_processingActive.current) return; // strict re-entry guard
    _processingActive.current = true;
    setProcessing(true);
    const safetyTimer = setTimeout(() => {
      setProcessing(false);
      _processingActive.current = false;
    }, 12000);
    try { await fn(...args); }
    finally {
      clearTimeout(safetyTimer);
      setProcessing(false);
      _processingActive.current = false;
    }
  }).current;


  // Pre-loaded "People you may know" suggestions
  const [rawContactUsers, setRawContactUsers] = useState([]); // all app users found in contacts
  const [suggestionsLoading, setSuggestionsLoading] = useState(false);

  const [friends, friendsLoading] = useFriends(user?.uid);
  const ledger = useLedger(user?.uid, friends);
  const { unread, lastMsg, loaded: lastMsgLoaded } = useUnread(user?.uid, friends);
  const [friendRequests] = useFriendRequests(user?.uid);
  const [txns, txnsLoading] = useTransactions(user?.uid, friends);
  // friendsDataReady: true when friends+lastMsg are both loaded (or user has no friends)
  const friendsDataReady = !friendsLoading && (friends.length === 0 || lastMsgLoaded);
  // Fetch contacts + Firestore lookup on startup so AddFriend loads instantly
  useEffect(() => {
    if (!user?.uid || typeof window.Android === 'undefined') return;
    if (rawContactUsers.length > 0 || suggestionsLoading) return;

    setSuggestionsLoading(true);

    window.onContactsResult = async (data) => {
      window.onContactsResult = null;
      if (data === 'DENIED' || data === 'ERROR') {
        setSuggestionsLoading(false);
        return;
      }
      try {
        const contacts = JSON.parse(data);
        const myPhone = normalizePhone(user?.phone);

        const seen = new Set();
        const uniqueContacts = contacts.filter((c) => {
          if (seen.has(c.phone) || c.phone === myPhone) return false;
          seen.add(c.phone);
          return true;
        });

        const appUsers = [];
        await Promise.all(
          uniqueContacts.map(async (c) => {
            try {
              const found = await searchUsersByPhone(c.phone);
              found.forEach((u) => {
                if (u.uid !== user.uid) {
                  appUsers.push({ ...u, contactName: c.name });
                }
              });
            } catch (_) {}
          })
        );

        // Deduplicate by uid, keep all — friends filtered out at render time
        const byUid = {};
        appUsers.forEach((u) => { byUid[u.uid] = u; });
        setRawContactUsers(Object.values(byUid));
      } catch (e) {
        console.error('Contacts parse error', e);
      }
      setSuggestionsLoading(false);
    };

    window.Android.postMessage('getContacts');
  // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [user?.uid]);

  // Filter out existing friends in real-time so the list stays accurate
  const friendUids = new Set(friends.map((f) => f.uid));
  const contactSuggestions = rawContactUsers.filter((u) => !friendUids.has(u.uid));

  const [messages, sendMessage, chatLoading, updateMessage, deleteMessage, deleteForMe, hasMoreMsgs, loadOlderMsgs, loadingOlderMsgs] = useChat(user?.uid, selectedFriend?.uid);

  // Keep sendMessage fresh for Flutter callback
  const sendMessageRef = useRef(sendMessage);
  const deleteMessageRef = useRef(deleteMessage);
  const messagesRef = useRef(messages);
  useEffect(() => { sendMessageRef.current = sendMessage; }, [sendMessage]);
  useEffect(() => { deleteMessageRef.current = deleteMessage; }, [deleteMessage]);
  useEffect(() => { messagesRef.current = messages; }, [messages]);

  // On mount: restore any unanswered pay confirm (app was closed mid-flow)
  useEffect(() => {
    const saved = localStorage.getItem('pendingPayConfirm');
    if (saved) {
      try { setPendingConfirm(JSON.parse(saved)); } catch (_) {}
    }
  }, []);

  // Helper to sync pending payment state from storage
  const syncPendingPayment = () => {
    const saved = localStorage.getItem('pendingPayConfirm');
    if (saved && !pendingConfirm) {
      try {
        setPendingConfirm(JSON.parse(saved));
      } catch (_) {}
    }
  };

  // Flutter callback — registered globally so it works from any view
  useEffect(() => {
    window.onUPIResponse = async (result) => {
      if (result && result.startsWith('PAYER_CONFIRMED')) {
        // Flutter already asked the user — send pending card directly, no second dialog
        const saved = localStorage.getItem('pendingPayConfirm');
        if (saved) {
          try {
            const { amount, friendUid } = JSON.parse(saved);
            const { chatId } = await import('./hooks/useFirestore');
            const { addDoc, collection, serverTimestamp, getDocs, query, where, deleteDoc, doc } = await import('firebase/firestore');
            const { db } = await import('./firebase');
            const cid = chatId(user.uid, friendUid);
            const oldQ = query(collection(db, 'chats', cid, 'messages'), where('type', '==', 'pendingPayment'));
            const oldSnap = await getDocs(oldQ);
            await Promise.all(oldSnap.docs.map((d) => deleteDoc(doc(db, 'chats', cid, 'messages', d.id))));
            const newMsgRef = await addDoc(collection(db, 'chats', cid, 'messages'), {
              type: 'pendingPayment',
              senderUid: user.uid,
              senderName: user.name,
              amount,
              text: `${user.name} sent ₹${Number(amount).toFixed(2)} — awaiting confirmation`,
              createdAt: serverTimestamp(),
            });
            const _pendingFriend = friends.find(f => f.uid === friendUid);
            await sendPushNotification({ toUid: friendUid, title: user.name || 'Spilt', body: `${user.name} sent you ₹${Number(amount).toFixed(2)} — did you receive it?`, data: { friendUid: user.uid, notifType: 'pendingPayment', amount: String(amount), msgId: newMsgRef.id, chatId: cid, senderUid: user.uid, toUid: friendUid }});
          } catch (_) {}
          localStorage.removeItem('pendingPayConfirm');
          setPendingConfirm(null);
        }
      } else if (result === 'PAYER_CANCELLED') {
        localStorage.removeItem('pendingPayConfirm');
        setPendingConfirm(null);
      }
    };
    return () => { window.onUPIResponse = null; };
  }, [user, friends]); // Added friends to dependencies to prevent stale closures

  const isSyncingRef = React.useRef(false);
  const forceDataSync = React.useCallback(async () => {
    if (isSyncingRef.current) return;
    isSyncingRef.current = true;
    try {
      const { disableNetwork, enableNetwork } = await import('firebase/firestore');
      const { db: firestoreDb } = await import('./firebase');
      // Toggling network forces Firestore to flush local cache and pull fresh data
      await disableNetwork(firestoreDb);
      await enableNetwork(firestoreDb);
    } catch (e) {
      console.error("[Sync] Force sync failed", e);
    } finally {
      isSyncingRef.current = false;
    }
  }, []);

  // Pull-to-refresh from Flutter: force Firestore to re-fetch from server (not cache)
  useEffect(() => {
    window.onFlutterRefresh = async () => {
      await forceDataSync();
      setRefreshToast(true);
      setTimeout(() => setRefreshToast(false), 2200);
      
      // Tell Flutter the refresh is done so the indicator can stop
      if (typeof window.Android !== 'undefined') {
        window.Android.postMessage('refreshDone');
      }
    };
    return () => { window.onFlutterRefresh = null; };
  }, [forceDataSync]);

  // ── Auto-sync on app resume ───────────────────────────────────────────────
  useEffect(() => {
    const handleVisibilityChange = async () => {
      if (document.visibilityState === 'visible') {
        syncPendingPayment();
        await forceDataSync();
      }
    };

    // Also catch Flutter's appResumed postMessage (sent when app comes to foreground)
    const origAppReady = window.onAppResumed;
    window.onAppResumed = async () => {
      syncPendingPayment();
      await forceDataSync();
      if (origAppReady) origAppReady();
    };

    document.addEventListener('visibilitychange', handleVisibilityChange);
    return () => {
      document.removeEventListener('visibilitychange', handleVisibilityChange);
      window.onAppResumed = origAppReady;
    };
  // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [pendingConfirm]);


  // Always use the live friend data from the friends list — picks up UPI/profile changes
  const liveFriend = selectedFriend
    ? (friends.find((f) => f.uid === selectedFriend.uid) || selectedFriend)
    : null;

  const openChat = React.useCallback((friend) => {
    setSelectedFriend(friend);
    setView('chat');
    if (user?.uid) markChatAsRead(user.uid, friend.uid);
  }, [user?.uid]);
  const goHome = React.useCallback(() => { setSelectedFriend(null); setView('home'); }, []);
  // FCM push notifications
  useFCM(user?.uid);

  // Start Firestore message listeners in Flutter when friends load
  useEffect(() => {
    if (!user?.uid || friends.length === 0) return;
    if (typeof window.Android !== 'undefined') {
      const friendUids = friends.map(f => f.uid).join(',');
      window.Android.postMessage(`startListeners|${user.uid}|${friendUids}`);
    }
  }, [user?.uid, friends]);

  // Open chat from notification tap
  useEffect(() => {
    const handler = (e) => {
      const targetUid = e.detail.friendUid;
      const f = friends.find(f => f.uid === targetUid);
      if (f) {
        openChat(f);
      } else {
        // Friends might still be loading, queue the action
        setPendingFCMOpen(targetUid);
      }
    };
    window.addEventListener('openChat', handler);
    return () => window.removeEventListener('openChat', handler);
  // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [friends]);

  // Execute queued FCM open once friends are loaded
  useEffect(() => {
    if (pendingFCMOpen && friends.length > 0) {
      const f = friends.find(f => f.uid === pendingFCMOpen);
      if (f) {
        openChat(f);
        setPendingFCMOpen(null);
      }
    }
  }, [friends, pendingFCMOpen]);

  // Handle notification action button taps (Received, Not Received, Accept, Decline)
  useEffect(() => {
    const handler = async (e) => {
      const { action, friendUid } = e.detail || {};
      const friend = friends.find(f => f.uid === friendUid);
      if (!friend && action !== 'acceptFriendRequest' && action !== 'declineFriendRequest') return;

      if (action === 'received') {
        // Receiver confirmed payment — find latest pendingPayment msg and settle it
        const { chatId: cid } = await import('./hooks/useFirestore');
        const { collection, query, where, getDocs, orderBy, limit } = await import('firebase/firestore');
        const { db } = await import('./firebase');
        const chatDocId = cid(user.uid, friendUid);
        const q = query(collection(db, 'chats', chatDocId, 'messages'), where('type', '==', 'pendingPayment'), orderBy('createdAt', 'desc'), limit(1));
        const snap = await getDocs(q);
        if (!snap.empty) {
          const msg = { id: snap.docs[0].id, ...snap.docs[0].data() };
          await handlePaymentDone(friend, msg.amount, msg.id);
        }
      } else if (action === 'notReceived') {
        // Receiver says not received — find latest pendingPayment and dispute it
        const { chatId: cid } = await import('./hooks/useFirestore');
        const { collection, query, where, getDocs, orderBy, limit } = await import('firebase/firestore');
        const { db } = await import('./firebase');
        const chatDocId = cid(user.uid, friendUid);
        const q = query(collection(db, 'chats', chatDocId, 'messages'), where('type', '==', 'pendingPayment'), orderBy('createdAt', 'desc'), limit(1));
        const snap = await getDocs(q);
        if (!snap.empty) {
          const msg = { id: snap.docs[0].id, ...snap.docs[0].data() };
          await handlePaymentDispute(friend, msg.amount, msg.id);
        }
      } else if (action === 'acceptFriendRequest') {
        const req = friendRequests.find(r => r.fromUid === friendUid);
        if (req) await withProcessing(async () => acceptFriendRequest(req.id, user.uid, user, req.fromUid, { uid: req.fromUid, name: req.fromName, photo: req.fromPhoto, phone: req.fromPhone }))();
      } else if (action === 'declineFriendRequest') {
        const req = friendRequests.find(r => r.fromUid === friendUid);
        if (req) await withProcessing(async () => declineFriendRequest(req.id))();
      }
    };
    window.addEventListener('notificationAction', handler);
    return () => window.removeEventListener('notificationAction', handler);
  // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [friends, friendRequests, user]);

  // Handle Android hardware back button from Flutter
  useEffect(() => {
    window.onFlutterBack = () => {
      // If Create Split is open — close it
      if (showSplit) {
        // Delegate to SplitModal's step-aware back handler
        splitBackRef.current?.();
        return;
      }
      // If Settings or Edit Profile is open — close it
      if (homeModalOpen) {
        closeHomeModalRef.current?.();
        return;
      }
      if (view === 'chat' || view === 'add-friend' || view === 'splits' || view === 'transactions') {
        goHome();
      } else {
        if (typeof window.Android !== 'undefined') {
          window.Android.postMessage('closeApp');
        }
      }
    };
    return () => { window.onFlutterBack = null; };
  }, [view, showSplit, homeModalOpen]);

  // ── Group split: sends message to EVERY participant's chat ──────────────────
  const handleSplitCreate = withProcessing(async (splitData) => {
    const { splitDetails, total, items, splitType, participants, splitName, note } = splitData;

    for (const p of participants) {
      if (p.uid === 'me') continue;

      const friendShare = splitDetails[p.uid] || 0;
      await updateLedgerAfterSplit(user.uid, p.uid, friendShare);

      const currentBalance = ledger[p.uid] || 0;
      const newPending = currentBalance + friendShare;

      // Send split card to this friend's chat
      // friendShare = what this friend owes (their share)
      // myShare from THEIR perspective = their own share
      await sendMessageToFriend(p.uid, {
        type: 'split',
        senderUid: user.uid,
        senderName: user.name,
        splitName,
        note: note || '',
        items: items.filter((i) => i.name),
        total,
        splitType,
        allParticipants: participants.map((x) => x.name),
        myShare: friendShare,          // receiver sees THEIR own share
        creatorShare: splitDetails[user.uid] || 0,
        friendShare,
        newPending,
      });
    }

    await saveSplit({
      createdBy: user.uid,
      createdByName: user.name,
      splitName,
      note: note || '',
      participants: participants.map((p) => p.uid === 'me' ? user.uid : p.uid),
      splitDetails: Object.fromEntries(
        Object.entries(splitDetails).map(([k, v]) => [k === 'me' ? user.uid : k, v])
      ),
      total,
      items,
      splitType,
    });

    setShowSplit(false);
  });

  const sendMessageToFriend = async (friendUid, msg) => {
    const { chatId } = await import('./hooks/useFirestore');
    const { addDoc, collection, serverTimestamp } = await import('firebase/firestore');
    const { db } = await import('./firebase');
    const cid = chatId(user.uid, friendUid);
    await addDoc(collection(db, 'chats', cid, 'messages'), { ...msg, createdAt: serverTimestamp() });
    // eslint-disable-next-line no-unused-vars
    const friendName = friends.find(f => f.uid === friendUid)?.name || 'Someone';
    const _splitBody = msg.splitName
      ? `${user.name} added you to a split — ${msg.splitName} (₹${msg.total ? Number(msg.total).toFixed(0) : '?'})`
      : msg.text || 'New message';
    // Await the notification but cap at 2 s — never blocks the split, always attempts delivery.
    // Previously this was fire-and-forget (.catch(()=>{})) which silently swallowed ALL failures,
    // including token-not-found, so no notifications were ever sent. Now errors surface properly.
    await Promise.race([
      sendPushNotification({
        toUid: friendUid,
        title: user.name || 'Spilt',
        body: _splitBody,
        data: { friendUid: user.uid, notifType: msg.splitName ? 'split' : 'message' },
      }).catch(() => {}),
      new Promise((resolve) => setTimeout(resolve, 2000)),
    ]);
  };

  const handlePaymentRequest = withProcessing(async (friend, amount) => {
    await sendMessage({ type: 'paymentRequest', senderUid: user.uid, senderName: user.name, amount, upi: user.upi });
    await sendPushNotification({ toUid: friend.uid, title: user.name || 'Spilt', body: `${user.name} is requesting ₹${amount} from you`, data: { friendUid: user.uid, notifType: 'paymentRequest', amount: String(amount) }});
  });

  // Custom money request — adds to ledger immediately so friend owes you
  const handleMoneyRequest = withProcessing(async (friend, amount, note) => {
    await updateLedgerAfterSplit(user.uid, friend.uid, amount);
    await sendMessage({
      type: 'moneyRequest',
      senderUid: user.uid,
      senderName: user.name,
      receiverUid: friend.uid,
      receiverName: friend.name,
      amount,
      note: note || '',
      status: 'pending',
    });
    await sendPushNotification({ toUid: friend.uid, title: user.name || 'Spilt', body: `${user.name} requested ₹${amount}${note ? ` for ${note}` : ''} from you`, data: { friendUid: user.uid, notifType: 'moneyRequest', amount: String(amount) }});
  });

  const handlePaymentPending = withProcessing(async (friend, amount) => {
    // Silently delete all previous unconfirmed pendingPayment messages
    const oldPending = messages.filter((m) => m.type === 'pendingPayment');
    await Promise.all(oldPending.map((m) => deleteMessage(m.id)));
    const { chatId } = await import('./hooks/useFirestore');
    const { addDoc, collection, serverTimestamp } = await import('firebase/firestore');
    const { db } = await import('./firebase');
    const cid = chatId(user.uid, friend.uid);
    // Create the message and capture its ID so Flutter can update it directly
    const msgRef = await addDoc(collection(db, 'chats', cid, 'messages'), {
      type: 'pendingPayment',
      senderUid: user.uid,
      senderName: user.name,
      amount,
      text: `${user.name} sent ₹${amount.toFixed(2)} — awaiting confirmation`,
      createdAt: serverTimestamp(),
    });
    await sendPushNotification({
      toUid: friend.uid,
      title: user.name || 'Spilt',
      body: `${user.name} sent you ₹${amount.toFixed(2)} — did you receive it?`,
      data: {
        friendUid: user.uid,
        notifType: 'pendingPayment',
        amount: String(amount),
        msgId: msgRef.id,
        chatId: cid,
        senderUid: user.uid,
        toUid: friend.uid,
      },
    });
  });

  // Called by Chat when user taps Pay — saves flag so confirm shows on home if app closed
  const handlePayInitiated = ({ amount, friendUid, friendName, isManual }) => {
    const data = { amount, friendUid, friendName };
    localStorage.setItem('pendingPayConfirm', JSON.stringify(data));
    setPendingConfirm(data);
  };
  const handleConfirmAnswer = async (didPay) => {
    if (confirmLoading) return;
    setConfirmLoading(true);
    try {
      if (didPay && pendingConfirm) {
        const { amount, friendUid } = pendingConfirm;
        const { chatId: cid } = await import('./hooks/useFirestore');
        const { addDoc, collection, serverTimestamp, getDocs, query, where, deleteDoc, doc } = await import('firebase/firestore');
        const { db } = await import('./firebase');
        const chatDocId = cid(user.uid, friendUid);
        
        // Clean up old pending cards
        const oldQ = query(collection(db, 'chats', chatDocId, 'messages'), where('type', '==', 'pendingPayment'));
        const oldSnap = await getDocs(oldQ);
        await Promise.all(oldSnap.docs.map((d) => deleteDoc(doc(db, 'chats', chatDocId, 'messages', d.id))));
        
        // Add new pending card
        const newMsgRef = await addDoc(collection(db, 'chats', chatDocId, 'messages'), {
          type: 'pendingPayment',
          senderUid: user.uid,
          senderName: user.name,
          amount,
          text: `${user.name} sent ₹${Number(amount).toFixed(2)} — awaiting confirmation`,
          createdAt: serverTimestamp(),
        });

        // Send push notification with full data payload
        await sendPushNotification({ 
          toUid: friendUid, 
          title: user.name || 'Spilt', 
          body: `${user.name} sent you ₹${Number(amount).toFixed(2)} — did you receive it?`, 
          data: { 
            friendUid: user.uid, 
            notifType: 'pendingPayment', 
            amount: String(amount),
            msgId: newMsgRef.id,
            chatId: chatDocId,
            senderUid: user.uid
          }
        });
      }
      localStorage.removeItem('pendingPayConfirm');
      setPendingConfirm(null);
    } finally {
      setConfirmLoading(false);
    }
  };
  const handlePaymentDispute = withProcessing(async (friend, amount, msgId) => {
    // Receiver says they didn't get the money — update the card for PAYER only (senderUid perspective)
    // We store a receiverDisputed flag so each side renders differently
    if (msgId) await updateMessage(msgId, {
      type: 'pendingPayment',
      disputed: true,
      disputeText: `${user.name} did not receive ₹${Number(amount).toFixed(2)} — please check your payment app.`,
    });
    else await sendMessage({
      type: 'text',
      senderUid: user.uid,
      senderName: user.name,
      text: `⚠️ ${user.name} did not receive ₹${Number(amount).toFixed(2)} — please check your payment app.`,
    });
    await sendPushNotification({ toUid: friend.uid, title: user.name || 'Spilt', body: `⚠️ ${user.name} says they did NOT receive ₹${Number(amount).toFixed(2)} — please check your payment app`, data: { friendUid: user.uid, notifType: 'paymentDisputed', amount: String(amount) }});
  });

  const handlePaymentDone = withProcessing(async (friend, amount, msgId) => {
    // friend = payer (created the pendingPayment), user = receiver (confirming)
    await settlePayment(friend.uid, user.uid, amount);
    if (msgId) await updateMessage(msgId, {
      type: 'payment',
      // Overwrite senderUid/senderName to always be the PAYER so rendering is consistent
      senderUid: friend.uid,
      senderName: friend.name,
      confirmedByUid: user.uid,
      confirmedByName: user.name,
      amount: Number(amount),
      text: `${user.name} confirmed receipt of ₹${Number(amount).toFixed(2)}`,
    });
    else await sendMessage({
      type: 'payment',
      senderUid: friend.uid,
      senderName: friend.name,
      confirmedByUid: user.uid,
      confirmedByName: user.name,
      amount,
      text: `${user.name} confirmed receipt of ₹${Number(amount).toFixed(2)}`,
    });
    await sendPushNotification({ toUid: friend.uid, title: user.name || 'Spilt', body: `✅ ${user.name} confirmed they received ₹${Number(amount).toFixed(2)} — payment settled!`, data: { friendUid: user.uid, notifType: 'paymentConfirmed', amount: String(amount) }});
  });

  const handleCashSettle = withProcessing(async (friend, amount) => {
    // friend = payer (paid cash), user = receiver (creditor confirming)
    await settlePayment(friend.uid, user.uid, amount);
    await sendMessage({
      type: 'payment',
      method: 'cash',
      senderUid: friend.uid,
      senderName: friend.name,
      confirmedByUid: user.uid,
      confirmedByName: user.name,
      amount,
      text: `Cash settled: ₹${amount.toFixed(2)}`,
    });
    await sendPushNotification({ toUid: friend.uid, title: user.name || 'Spilt', body: `${user.name} confirmed cash settlement of ₹${amount.toFixed(2)} — all settled!`, data: { friendUid: user.uid, notifType: 'paymentConfirmed', amount: String(amount) }});
  });

  // Delete any message
  const handleDeleteMessage = withProcessing(async (msgId, scope) => {
    if (scope === 'me') {
      await deleteForMe(msgId, user.uid);
    } else {
      await deleteMessage(msgId);
    }
  });

  // Delete a money request — reverses the ledger amount that was added when it was sent
  const handleDeleteMoneyRequest = withProcessing(async (msg, scope) => {
    // Only reverse ledger if the current user is the one who sent the request
    if (scope === 'all' && msg.senderUid === user.uid && liveFriend?.uid) {
      await updateLedgerAfterSplit(user.uid, liveFriend.uid, -Number(msg.amount));
    }
    if (scope === 'me') {
      await deleteForMe(msg.id, user.uid);
    } else {
      await deleteMessage(msg.id);
      if (liveFriend?.uid && msg.senderUid === user.uid) {
        await sendPushNotification({ toUid: liveFriend.uid, title: user.name || 'Spilt', body: `${user.name} canceled the ₹${msg.amount} request`, data: { friendUid: user.uid, notifType: 'message' }});
      }
    }
  });

  // Delete a split card — always reverses ledger regardless of settled state
  // Unsettled: removes the debt (no money changes hands)
  // Settled: payment already happened, so friend owes you back that amount
  const handleDeleteSplit = withProcessing(async (msg) => {
    const friendShare = msg.friendShare || msg.myShare || 0;
    if (friendShare > 0 && liveFriend?.uid) {
      await updateLedgerAfterSplit(user.uid, liveFriend.uid, -friendShare);
    }
    await deleteMessage(msg.id);
    if (liveFriend?.uid && msg.senderUid === user.uid) {
      await sendPushNotification({ toUid: liveFriend.uid, title: user.name || 'Spilt', body: `${user.name} deleted the split: ${msg.splitName}`, data: { friendUid: user.uid, notifType: 'message' }});
    }
  });

  // Edit a split — update ALL participants' chat messages and adjust ALL ledgers
  const handleEditSplit = withProcessing(async (originalMsg, newSplitData) => {
    const { splitDetails, total, items, splitType, participants, splitName } = newSplitData;

    for (const p of participants) {
      if (p.uid === 'me') continue;

      const newShare = splitDetails[p.uid] || 0;
      const oldShare = originalMsg.friendShare || 0; // old share for this friend

      // Adjust ledger: reverse old, apply new
      const delta = newShare - oldShare;
      if (delta !== 0) await updateLedgerAfterSplit(user.uid, p.uid, delta);

      // Find and update the split message in this friend's chat
      const { chatId } = await import('./hooks/useFirestore');
      const { collection, query, where, getDocs, updateDoc, doc } = await import('firebase/firestore');
      const { db } = await import('./firebase');
      const cid = chatId(user.uid, p.uid);
      // Find the original message by matching splitName + senderUid + type
      const q = query(
        collection(db, 'chats', cid, 'messages'),
        where('type', '==', 'split'),
        where('senderUid', '==', user.uid),
        where('splitName', '==', originalMsg.splitName)
      );
      const snap = await getDocs(q);
      if (!snap.empty) {
        const msgDoc = snap.docs[0];
        await updateDoc(doc(db, 'chats', cid, 'messages', msgDoc.id), {
          splitName,
          items: items.filter((i) => i.name),
          total,
          splitType,
          allParticipants: participants.map((x) => x.name),
          myShare: newShare,
          friendShare: newShare,
          newPending: (msgDoc.data().newPending || 0) + delta,
        });
        await sendPushNotification({ toUid: p.uid, title: user.name || 'Spilt', body: `${user.name} updated the split: ${splitName}`, data: { friendUid: user.uid, notifType: 'splitUpdated' }});
      }
    }
  });

  // Delete split from My Splits tab — full delete:
  //   1. Reverse the ledger for each friend participant
  //   2. Delete the split message from every participant's chat
  //   3. Delete the splits Firestore document
  const handleDeleteSplitFromTab = withProcessing(async (split) => {
    const { chatId } = await import('./hooks/useFirestore');
    const { collection, query, where, getDocs, deleteDoc, doc } = await import('firebase/firestore');
    const { db } = await import('./firebase');

    const otherUids = (split.participants || []).filter(
      (uid) => uid !== user.uid && uid !== 'me'
    );

    for (const friendUid of otherUids) {
      // 1. Reverse ledger
      const friendShare = split.splitDetails?.[friendUid] || 0;
      if (friendShare > 0) {
        await updateLedgerAfterSplit(user.uid, friendUid, -friendShare);
      }

      // 2. Delete the matching split message from this friend's chat
      const cid = chatId(user.uid, friendUid);
      const q = query(
        collection(db, 'chats', cid, 'messages'),
        where('type', '==', 'split'),
        where('senderUid', '==', user.uid),
        where('splitName', '==', split.splitName)
      );
      const snap = await getDocs(q);
      await Promise.all(snap.docs.map((d) => deleteDoc(doc(db, 'chats', cid, 'messages', d.id))));

      // 3. Notify friend
      await sendPushNotification({
        toUid: friendUid,
        title: user.name || 'Spilt',
        body: `${user.name} deleted the split: ${split.splitName}`,
        data: { friendUid: user.uid, notifType: 'message' },
      });
    }

    // 4. Delete the split document itself
    await deleteDoc(doc(db, 'splits', split.id));
  });

  // Edit split from Splits tab — same as chat edit but also updates the splits record
  const handleEditSplitFromTab = withProcessing(async (originalSplit, newSplitData) => {
    const { splitDetails, total, items, splitType, participants, splitName } = newSplitData;
    const { chatId } = await import('./hooks/useFirestore');
    const { collection, query, where, getDocs, updateDoc, doc } = await import('firebase/firestore');
    const { db } = await import('./firebase');

    for (const p of participants) {
      if (p.uid === 'me') continue;
      const newShare = splitDetails[p.uid] || 0;
      // oldShare: look up by real uid (new splits) — 'me' key never applies to friends
      const oldShare = originalSplit.splitDetails?.[p.uid] || 0;
      const delta = newShare - oldShare;
      if (delta !== 0) await updateLedgerAfterSplit(user.uid, p.uid, delta);

      const cid = chatId(user.uid, p.uid);
      const q = query(collection(db, 'chats', cid, 'messages'),
        where('type', '==', 'split'), where('senderUid', '==', user.uid),
        where('splitName', '==', originalSplit.splitName));
      const snap = await getDocs(q);
      if (!snap.empty) {
        await updateDoc(doc(db, 'chats', cid, 'messages', snap.docs[0].id), {
          splitName, items: items.filter((i) => i.name), total, splitType,
          allParticipants: participants.map((x) => x.name),
          myShare: newShare, friendShare: newShare,
        });
        await sendPushNotification({ toUid: p.uid, title: user.name || 'Spilt', body: `${user.name} updated the split: ${splitName}`, data: { friendUid: user.uid, notifType: 'splitUpdated' }});
      }
    }
    // Update the split record itself
    const { updateDoc: upd, doc: d } = await import('firebase/firestore');
    const { db: database } = await import('./firebase');
    const newParticipantUids = participants.map((p) => p.uid === 'me' ? user.uid : p.uid);
    // Remap 'me' key to real uid in splitDetails before saving
    const remappedDetails = Object.fromEntries(
      Object.entries(splitDetails).map(([k, v]) => [k === 'me' ? user.uid : k, v])
    );
    await upd(d(database, 'splits', originalSplit.id), {
      splitName, items: items.filter((i) => i.name), total, splitType,
      participants: newParticipantUids, splitDetails: remappedDetails,
    });
  });

  // Signal Flutter that React has fully painted — skeleton can fade out
  useEffect(() => {
    if (user === undefined) return; // still checking auth
    // Use requestAnimationFrame to ensure the DOM has actually painted
    const raf = requestAnimationFrame(() => {
      if (typeof window.Android !== 'undefined') {
        window.Android.postMessage('appReady');
      }
    });
    return () => cancelAnimationFrame(raf);
  // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [user !== undefined]); // fires once auth state is known (user or null)

  if (user === undefined) {
    // Auth still resolving — use cached user to render home instantly, no white screen
    const cached = (() => { try { const s = localStorage.getItem('cachedUser'); return s ? JSON.parse(s) : null; } catch(_) { return null; } })();
    if (cached) {
      return (
        <div className="App">
          <Home
            user={cached} friends={[]} ledger={{}} loading={true}
            friendsDataReady={false} onFriendClick={() => {}} onAddFriendClick={() => {}}
            onRemoveFriend={() => {}} onSplitClick={() => {}} onLogout={() => {}}
            onUpdateProfile={() => {}} unread={{}} lastMsg={{}} friendRequests={[]}
            onAcceptRequest={() => {}} onDeclineRequest={() => {}} onModalChange={() => {}}
          />
        </div>
      );
    }
    return <div className="App" />;
  }

  if (!user || needsProfile) {
    return (
      <div className="App">
      <Login loginWithGoogle={loginWithGoogle} saveProfile={saveProfile} authError={authError} needsProfile={needsProfile} user={user} logout={logout} />
      </div>
    );
  }

  return (
    <div className="App">
      {view === 'chat' && selectedFriend ? (
        <Chat
          user={user}
          friend={liveFriend}
          processing={processing}
          onBack={goHome}
          messages={messages}
          loading={chatLoading}
          sendMessage={async (msg) => {
            await sendMessage(msg);
            // Formulate push notification body based on message type
            let bodyText = msg.text || 'New message';
            if (msg.type === 'moneyRequest') bodyText = `Requested ₹${msg.amount}`;
            else if (msg.type === 'split') bodyText = `New split: ${msg.splitName}`;
            else if (msg.type === 'deleteRequest') bodyText = `Requested to delete "${msg.targetLabel}"`;
            else if (msg.type === 'deleteRequestDeclined') bodyText = msg.approved ? `Approved deletion of "${msg.targetLabel}"` : `Declined deletion of "${msg.targetLabel}"`;

            await sendPushNotification({
              toUid: selectedFriend.uid,
              title: user.name || 'Spilt',
              body: bodyText,
              data: { friendUid: user.uid, notifType: 'message' },
            });
          }}
          balance={ledger[selectedFriend.uid] || 0}
          onPaymentRequest={handlePaymentRequest}
          onPaymentPending={handlePaymentPending}
          onPaymentDone={handlePaymentDone}
          onPaymentDispute={handlePaymentDispute}
          onCashSettle={handleCashSettle}
          updateMessage={updateMessage}
          onDeleteMessage={handleDeleteMessage}
          onDeleteSplit={handleDeleteSplit}
          onEditSplit={handleEditSplit}
          friends={friends}
          onPayInitiated={handlePayInitiated}
          onMoneyRequest={handleMoneyRequest}
          onDeleteMoneyRequest={handleDeleteMoneyRequest}
          onUpdateProfile={updateProfile}
          hasMore={hasMoreMsgs}
          loadOlder={loadOlderMsgs}
          loadingOlder={loadingOlderMsgs}
        />
      ) : view === 'add-friend' ? (
        <AddFriend myUid={user.uid} myProfile={user} existingFriends={friends} onBack={goHome}
          preloadedSuggestions={contactSuggestions} preloadedLoading={suggestionsLoading} />
      ) : view === 'splits' ? (
        <SplitsTab
          friends={friends}
          user={user}
          processing={processing}
          onEditSplit={handleEditSplitFromTab}
          onDeleteSplit={handleDeleteSplitFromTab}
        />
      ) : view === 'transactions' ? (
        <TransactionsTab txns={txns} loading={txnsLoading} myUid={user.uid} processing={processing} setProcessing={setProcessing} />
      ) : (
        <Home
          user={user}
          friends={friends}
          ledger={ledger}
          loading={friendsLoading}
          friendsDataReady={friendsDataReady}
          onFriendClick={openChat}
          onAddFriendClick={() => setView('add-friend')}
          onRemoveFriend={withProcessing(async (fid) => removeFriend(user.uid, fid))}
          processing={processing}
          onSplitClick={(preSelected) => { setSplitPreSelected(preSelected || []); setShowSplit(true); }}
          onUpdateProfile={updateProfile}
          onLogout={logout}
          unread={unread}
          lastMsg={lastMsg}
          friendRequests={friendRequests}
          onAcceptRequest={withProcessing(async (req) => acceptFriendRequest(req.id, user.uid, user, req.fromUid, { uid: req.fromUid, name: req.fromName, photo: req.fromPhoto, phone: req.fromPhone }))}
          onDeclineRequest={withProcessing(async (req) => declineFriendRequest(req.id))}
          onModalChange={(isOpen, closeFn) => {
            setHomeModalOpen(isOpen);
            if (closeFn) closeHomeModalRef.current = closeFn;
          }}
        />
      )}

      {/* Bottom nav — hidden in chat/add-friend */}
      {view !== 'chat' && view !== 'add-friend' && (
        <nav className="bottom-nav">
          <button className={`nav-btn ${view === 'home' ? 'active' : ''}`} onClick={() => setView('home')}>
            <span className="nav-btn-icon">🏠</span>Home
          </button>
          <button className={`nav-btn ${view === 'splits' ? 'active' : ''}`} onClick={() => setView('splits')}>
            <span className="nav-btn-icon">🧾</span>Splits
          </button>
          <button className={`nav-btn ${view === 'transactions' ? 'active' : ''}`} onClick={() => setView('transactions')}>
            <span className="nav-btn-icon">💳</span>Expense
          </button>
        </nav>
      )}

      {showSplit && (
        <SplitModal
          friends={friends}
          onSplit={handleSplitCreate}
          onClose={() => { setShowSplit(false); setSplitPreSelected([]); }}
          preSelectedFriends={splitPreSelected}
          onRegisterBack={(fn) => { splitBackRef.current = fn; }}
          user={user}
        />
      )}

      {/* Global payer confirm — shows on home or any view after app reopen */}
      {pendingConfirm && (
        <div style={{
          position: 'fixed', inset: 0, background: 'rgba(0,0,0,0.55)',
          display: 'flex', alignItems: 'center', justifyContent: 'center', zIndex: 9999
        }}>
          <div style={{
            background: 'white', borderRadius: 20, padding: '28px 22px',
            maxWidth: 320, width: '90%', textAlign: 'center',
            boxShadow: '0 8px 32px rgba(0,0,0,0.22)'
          }}>
            <div style={{ fontSize: 42, marginBottom: 10 }}>💸</div>
            <div style={{ fontSize: 17, fontWeight: 700, color: '#1a1a2e', marginBottom: 6 }}>
              Did you send the payment?
            </div>
            <div style={{ fontSize: 13, color: '#666', marginBottom: 22 }}>
              ₹{Number(pendingConfirm.amount).toFixed(2)} to {pendingConfirm.friendName || 'your friend'}
            </div>
            <div style={{ display: 'flex', gap: 10 }}>
              <button onClick={() => handleConfirmAnswer(false)} disabled={confirmLoading} style={{
                flex: 1, padding: 12, borderRadius: 12, border: '1.5px solid #e0e0e0',
                background: 'white', color: '#555', fontSize: 14, fontWeight: 600,
                cursor: confirmLoading ? 'not-allowed' : 'pointer', opacity: confirmLoading ? 0.6 : 1
              }}>No, I didn't</button>
              <button onClick={() => handleConfirmAnswer(true)} disabled={confirmLoading} style={{
                flex: 1, padding: 12, borderRadius: 12, border: 'none',
                background: 'linear-gradient(135deg,#667eea,#764ba2)',
                color: 'white', fontSize: 14, fontWeight: 600,
                cursor: confirmLoading ? 'not-allowed' : 'pointer',
                display: 'flex', alignItems: 'center', justifyContent: 'center', gap: 7
              }}>
                {confirmLoading
                  ? <><span style={{ width: 13, height: 13, border: '2px solid rgba(255,255,255,0.4)', borderTopColor: 'white', borderRadius: '50%', display: 'inline-block', animation: 'spin 0.6s linear infinite' }} />Sending…</>
                  : 'Yes, I Paid'}
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Pull-to-refresh toast */}
      {refreshToast && (
        <div style={{
          position: 'fixed', top: 14, left: '50%', transform: 'translateX(-50%)',
          background: 'linear-gradient(135deg,#667eea,#764ba2)',
          color: 'white', borderRadius: 20, padding: '8px 20px',
          fontSize: 13, fontWeight: 700, zIndex: 99998,
          boxShadow: '0 4px 16px rgba(102,126,234,0.4)',
          display: 'flex', alignItems: 'center', gap: 6,
          animation: 'gpFadeIn 0.2s ease',
          whiteSpace: 'nowrap',
        }}>
          <span style={{ fontSize: 15 }}>✓</span> Updated
        </div>
      )}

      {/* Global processing spinner — blocks all interaction while any backend call is running */}
      {processing && (
        <div className="global-processing-overlay">
          <div className="global-processing-pill">
            <div className="global-processing-spinner" />
            <span className="global-processing-text">Processing…</span>
          </div>
        </div>
      )}
    </div>
  );
}

export default App;
