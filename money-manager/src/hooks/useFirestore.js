import { useState, useEffect, useMemo } from 'react';
import {
  collection, doc, setDoc, getDoc, getDocs,
  onSnapshot, query, where, serverTimestamp, deleteDoc, addDoc,
} from 'firebase/firestore';
import { db } from '../firebase';
import { sendPushNotification } from './useFCM';

/**
 * Firestore helpers for friends and ledger.
 *
 * Firestore structure:
 *   users/{uid}                        — user profile
 *   users/{uid}/friends/{friendUid}    — friend entry
 *   ledger/{chatId}                    — { [uid]: balance } where chatId = sortedPair(uid1,uid2)
 *   splits/{splitId}                   — split record
 */

/** Deterministic chat/ledger ID for a pair of users */
export const chatId = (uid1, uid2) => [uid1, uid2].sort().join('_');

// ─── Friends ──────────────────────────────────────────────────────────────────

/**
 * Real-time friends list for a user.
 * Always fetches fresh profile (name, photo, phone) from users/{friendUid}
 * so changes made by the friend are reflected immediately.
 * Returns [friends, loading]
 */
export const useFriends = (uid) => {
  const [friends, setFriends] = useState([]);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    if (!uid) return;

    try {
      const cachedStr = localStorage.getItem(`friends_${uid}`);
      if (cachedStr) {
        const cachedArr = JSON.parse(cachedStr);
        if (cachedArr.length > 0) {
          setFriends(cachedArr);
          setLoading(false);
        }
      }
    } catch (_) {}

    const ref = collection(db, 'users', uid, 'friends');

    let profileUnsubs = [];

    const unsub = onSnapshot(ref, { includeMetadataChanges: false }, (snap) => {
      const entries = snap.docs.map((d) => ({ id: d.id, ...d.data() }));
      entries.sort((a, b) => (a.name || '').localeCompare(b.name || ''));

      // Show friends immediately from cache — no waiting for profile enrichment
      setFriends((prev) => {
        const prevMap = Object.fromEntries(prev.map((f) => [f.uid, f]));
        const next = entries.map((e) => prevMap[e.uid] || e);
        localStorage.setItem(`friends_${uid}`, JSON.stringify(next));
        return next;
      });
      setLoading(false);

      profileUnsubs.forEach((u) => u());
      profileUnsubs = [];

      // Enrich profiles in background — updates arrive after initial render
      entries.forEach((entry) => {
        const profileUnsub = onSnapshot(
          doc(db, 'users', entry.uid),
          { includeMetadataChanges: false },
          (profileSnap) => {
            if (!profileSnap.exists()) return;
            const p = profileSnap.data();
            setFriends((prev) => {
              const next = prev.map((f) =>
                f.uid === entry.uid
                  ? { ...f, name: p.name || f.name, phone: p.phone || f.phone || '',
                      photo: p.photo || '', upi: p.upi || f.upi || '', upiIds: p.upiIds || [] }
                  : f
              );
              localStorage.setItem(`friends_${uid}`, JSON.stringify(next));
              return next;
            });
          }
        );
        profileUnsubs.push(profileUnsub);
      });
    });

    return () => {
      unsub();
      profileUnsubs.forEach((u) => u());
    };
  }, [uid]);

  return [friends, loading];
};

/**
 * Add a friend to both users' friend sub-collections.
 */
export const addFriend = async (myUid, myProfile, friendUid, friendProfile) => {
  await Promise.all([
    setDoc(doc(db, 'users', myUid, 'friends', friendUid), {
      uid: friendUid,
      name: friendProfile.name,
      phone: friendProfile.phone || '',
      photo: friendProfile.photo || '',
      upi: friendProfile.upi || '',
      addedAt: serverTimestamp(),
    }),
    setDoc(doc(db, 'users', friendUid, 'friends', myUid), {
      uid: myUid,
      name: myProfile.name,
      phone: myProfile.phone || '',
      photo: myProfile.photo || '',
      upi: myProfile.upi || '',
      addedAt: serverTimestamp(),
    }),
  ]);
};

/**
 * Remove a friend — removes from both users' friend lists and clears chat history.
 * Splits are NOT touched — they remain visible in My Splits and My Expenses
 * with the stored participant name shown (not the firebase UID).
 */
export const removeFriend = async (myUid, friendUid) => {
  const id = chatId(myUid, friendUid);

  // 1. Delete all messages in the shared chat (chat history is cleared)
  try {
    const msgsSnap = await getDocs(collection(db, 'chats', id, 'messages'));
    await Promise.all(msgsSnap.docs.map((d) => deleteDoc(doc(db, 'chats', id, 'messages', d.id))));
    await deleteDoc(doc(db, 'chats', id));
  } catch (_) {}

  // 2. Remove the friend relationship entries from both sides.
  //    Splits and balances are intentionally left untouched.
  await Promise.all([
    deleteDoc(doc(db, 'users', myUid, 'friends', friendUid)),
    deleteDoc(doc(db, 'users', friendUid, 'friends', myUid)),
  ]);
};


// ─── Friend Requests ─────────────────────────────────────────────────────────

/**
 * Send a friend request.
 * Writes to friendRequests collection with status 'pending'.
 */
export const sendFriendRequest = async (fromUid, fromProfile, toUid) => {
  // Check if request already exists
  const q = query(
    collection(db, 'friendRequests'),
    where('fromUid', '==', fromUid),
    where('toUid', '==', toUid),
    where('status', '==', 'pending'),
  );
  const snap = await getDocs(q);
  if (!snap.empty) return; // already sent

  const ref = await addDoc(collection(db, 'friendRequests'), {
    fromUid,
    toUid,
    fromName: fromProfile.name || '',
    fromPhoto: fromProfile.photo || '',
    fromPhone: fromProfile.phone || '',
    status: 'pending',
    createdAt: serverTimestamp(),
  });
  await sendPushNotification({
    toUid,
    title: fromProfile.name || 'Spilt',
    body: `${fromProfile.name} sent you a friend request on SpiltPay`,
    data: {
      notifType: 'friendRequest',
      fromUid,
      toUid,
      requestId: ref.id,
    },
  });
};

/**
 * Accept a friend request — adds both users as friends and deletes the request.
 */
export const acceptFriendRequest = async (requestId, myUid, myProfile, fromUid, fromProfile) => {
  await addFriend(myUid, myProfile, fromUid, fromProfile);
  await deleteDoc(doc(db, 'friendRequests', requestId));
  await sendPushNotification({
    toUid: fromUid,
    title: myProfile.name || 'Spilt',
    body: `${myProfile.name} accepted your friend request — you can now split expenses!`,
    data: { friendUid: myUid, notifType: 'friendAccepted' },
  });
};

/**
 * Decline a friend request — just deletes it.
 */
export const declineFriendRequest = async (requestId) => {
  await deleteDoc(doc(db, 'friendRequests', requestId));
};

/**
 * Real-time incoming friend requests for a user.
 * Returns [requests, loading]
 */
export const useFriendRequests = (uid) => {
  const [requests, setRequests] = useState([]);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    if (!uid) return;
    const q = query(
      collection(db, 'friendRequests'),
      where('toUid', '==', uid),
      where('status', '==', 'pending'),
    );
    const unsub = onSnapshot(q, (snap) => {
      setRequests(snap.docs.map(d => ({ id: d.id, ...d.data() })));
      setLoading(false);
    });
    return unsub;
  }, [uid]);

  return [requests, loading];
};

/**
 * Check if a pending request already exists between two users (either direction).
 */
export const checkPendingRequest = async (myUid, friendUid) => {
  const [q1, q2] = [
    query(collection(db, 'friendRequests'), where('fromUid', '==', myUid), where('toUid', '==', friendUid), where('status', '==', 'pending')),
    query(collection(db, 'friendRequests'), where('fromUid', '==', friendUid), where('toUid', '==', myUid), where('status', '==', 'pending')),
  ];
  const [s1, s2] = await Promise.all([getDocs(q1), getDocs(q2)]);
  if (!s1.empty) return 'sent';
  if (!s2.empty) return 'received';
  return null;
};

// ─── User search ──────────────────────────────────────────────────────────────

/**
 * Search users by phone number.
 */
export const searchUsersByPhone = async (phone) => {
  const q = query(collection(db, 'users'), where('phone', '==', phone));
  const snap = await getDocs(q);
  return snap.docs.map((d) => ({ uid: d.id, ...d.data() }));
};

/**
 * Search users by name (prefix, case-sensitive Firestore limitation).
 * For a real app use Algolia/Typesense; this does a full collection scan.
 */
export const searchUsersByName = async (name) => {
  const snap = await getDocs(collection(db, 'users'));
  return snap.docs
    .map((d) => ({ uid: d.id, ...d.data() }))
    .filter((u) => u.name?.toLowerCase().includes(name.toLowerCase()));
};

// ─── Ledger ───────────────────────────────────────────────────────────────────

/**
 * Real-time ledger balances for all friends.
 * Returns { [friendUid]: balance } where positive = friend owes you.
 */
export const useLedger = (myUid, friends) => {
  const [ledger, setLedger] = useState({});

  // Stable key — only re-subscribe when friend UIDs change, not on every profile update
  const friendUidKey = useMemo(() => friends.map(f => f.uid).sort().join(','), [friends]);

  useEffect(() => {
    if (!myUid) return;

    if (friends.length === 0) {
      setLedger({});
      return;
    }

    // ── Cache-first: render instantly from localStorage ───────────────────────
    try {
      const cachedStr = localStorage.getItem(`ledger_${myUid}`);
      if (cachedStr) {
        const cached = JSON.parse(cachedStr);
        if (Object.keys(cached).length > 0) {
          // Only keep keys that are still friends
          const friendUidSet = new Set(friends.map(f => f.uid));
          const pruned = {};
          for (const k of Object.keys(cached)) {
            if (friendUidSet.has(k)) pruned[k] = cached[k];
          }
          if (Object.keys(pruned).length > 0) setLedger(pruned);
        }
      }
    } catch (_) {}

    // ── Live Firestore listeners update in background ─────────────────────────
    const friendUids = new Set(friends.map(f => f.uid));

    const unsubs = friends.map((friend) => {
      const id = chatId(myUid, friend.uid);
      return onSnapshot(doc(db, 'ledger', id), (snap) => {
        if (snap.exists()) {
          const data = snap.data();
          const myBalance = data[myUid] || 0;
          setLedger((prev) => {
            const next = {};
            for (const k of Object.keys(prev)) {
              if (friendUids.has(k)) next[k] = prev[k];
            }
            next[friend.uid] = myBalance;
            // Persist updated ledger to localStorage
            try { localStorage.setItem(`ledger_${myUid}`, JSON.stringify(next)); } catch (_) {}
            return next;
          });
        } else {
          setLedger((prev) => {
            const next = { ...prev };
            delete next[friend.uid];
            try { localStorage.setItem(`ledger_${myUid}`, JSON.stringify(next)); } catch (_) {}
            return next;
          });
        }
      });
    });

    // Prune stale keys immediately when friends list shrinks
    setLedger((prev) => {
      const next = {};
      for (const k of Object.keys(prev)) {
        if (friendUids.has(k)) next[k] = prev[k];
      }
      return next;
    });

    return () => unsubs.forEach((u) => u());
  }, [myUid, friendUidKey]); // eslint-disable-line react-hooks/exhaustive-deps

  return ledger;
};

/**
 * Update ledger after a split.
 * friendOwesMe = amount the friend owes me (their share).
 * Writes both sides so each user sees the correct balance.
 */
export const updateLedgerAfterSplit = async (myUid, friendUid, friendOwesMe) => {
  const id = chatId(myUid, friendUid);
  const ref = doc(db, 'ledger', id);
  const snap = await getDoc(ref);
  const data = snap.exists() ? snap.data() : {};
  const currentMine = data[myUid] || 0;       // what friend owes me
  const currentFriend = data[friendUid] || 0; // what I owe friend (should be mirror)
  await setDoc(ref, {
    [myUid]: currentMine + friendOwesMe,       // creator: friend owes me more
    [friendUid]: currentFriend - friendOwesMe, // friend: I owe creator more (negative)
  }, { merge: true });
};

/**
 * Update ledger after a payment.
 * amount = how much was paid (positive number).
 * paidBy = uid of who paid.
 */
export const updateLedgerAfterPayment = async (myUid, friendUid, amount) => {
  const id = chatId(myUid, friendUid);
  const ref = doc(db, 'ledger', id);
  const snap = await getDoc(ref);
  const current = snap.exists() ? (snap.data()[myUid] || 0) : 0;
  // Friend paid me → reduce what they owe me
  await setDoc(ref, { [myUid]: current - amount }, { merge: true });
};

// ─── Splits ───────────────────────────────────────────────────────────────────

/**
 * Settle a payment (cash or GPay).
 * payerUid = who is paying, receiverUid = who receives.
 * amount = amount being settled (partial, full, or over).
 * - If amount <= pending: reduces pending
 * - If amount > pending: excess becomes a borrow (balance flips)
 * Updates BOTH sides of the ledger.
 */
export const settlePayment = async (payerUid, receiverUid, amount) => {
  const id = chatId(payerUid, receiverUid);
  const ref = doc(db, 'ledger', id);
  const snap = await getDoc(ref);
  const data = snap.exists() ? snap.data() : {};

  // receiverUid's key = what receiver is owed (positive = payer owes receiver)
  // payerUid's key = payer's view (negative = payer owes)
  const receiverBalance = data[receiverUid] || 0;
  const newReceiverBalance = receiverBalance - amount;

  await setDoc(ref, {
    [receiverUid]: newReceiverBalance,
    [payerUid]: -newReceiverBalance,
  }, { merge: true });
};

/**
 * Reverse a split — removes each participant's share from the ledger.
 * splitDetails = { [uid]: amount }
 */
export const reverseSplit = async (creatorUid, splitDetails) => {
  for (const [friendUid, amount] of Object.entries(splitDetails)) {
    if (friendUid === creatorUid || !amount) continue;
    const id = chatId(creatorUid, friendUid);
    const ref = doc(db, 'ledger', id);
    const snap = await getDoc(ref);
    const data = snap.exists() ? snap.data() : {};
    const currentMine = data[creatorUid] || 0;
    const currentFriend = data[friendUid] || 0;
    await setDoc(ref, {
      [creatorUid]: currentMine - amount,
      [friendUid]: currentFriend + amount,
    }, { merge: true });
  }
};

/**
 * Save a split record to Firestore.
 */
export const saveSplit = async (splitData) => {
  // addDoc is already statically imported at the top — no dynamic import needed
  const ref = await addDoc(collection(db, 'splits'), { ...splitData, createdAt: serverTimestamp() });
  return ref.id;
};

/**
 * Save a custom (manual) expense for a user.
 */
export const saveCustomExpense = async (uid, { name, amount, note, date }) => {
  const { addDoc, Timestamp } = await import('firebase/firestore');
  const ts = date ? Timestamp.fromDate(new Date(date)) : serverTimestamp();
  await addDoc(collection(db, 'customExpenses'), {
    uid,
    splitName: name,
    myShare: Number(amount),
    note: note || '',
    createdAt: ts,
    isCustom: true,
  });
};

/**
 * Delete a custom expense by document ID.
 */
export const deleteCustomExpense = async (id) => {
  await deleteDoc(doc(db, 'customExpenses', id));
};

/**
 * Delete a transaction (payment message) from a chat.
 */
export const deleteTransaction = async (uid1, uid2, msgId) => {
  const cid = chatId(uid1, uid2);
  await deleteDoc(doc(db, 'chats', cid, 'messages', msgId));
};
