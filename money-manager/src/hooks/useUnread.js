import { useState, useEffect, useMemo } from 'react';
import {
  doc, setDoc, onSnapshot,
  collection, query, orderBy, limit, serverTimestamp,
} from 'firebase/firestore';
import { db } from '../firebase';
import { chatId } from './useFirestore';

/**
 * Real-time unread state + last message timestamp per friend.
 * Returns { unread: { [friendUid]: bool }, lastMsg: { [friendUid]: number } }
 *
 * Strategy: listen to the latest message in each chat.
 * Compare its createdAt against my lastRead timestamp.
 * If the latest message was sent by the friend AND after my lastRead → unread.
 */
export const useUnread = (myUid, friends) => {
  const [unread, setUnread] = useState({});
  const [lastMsg, setLastMsg] = useState({});
  const [loaded, setLoaded] = useState(false);

  useEffect(() => {
    if (Object.keys(lastMsg).length > 0) {
      localStorage.setItem(`lastMsg_${myUid}`, JSON.stringify(lastMsg));
    }
  }, [lastMsg, myUid]);

  // Stable key — only re-subscribe when friend UIDs change, not on every profile update
  const friendUidKey = useMemo(() => friends.map(f => f.uid).sort().join(','), [friends]);

  useEffect(() => {
    if (!myUid || friends.length === 0) return;

    try {
      const cachedStr = localStorage.getItem(`lastMsg_${myUid}`);
      if (cachedStr) {
        const cachedObj = JSON.parse(cachedStr);
        if (Object.keys(cachedObj).length > 0) {
          setLastMsg(cachedObj);
          setLoaded(true);
        }
      }
    } catch (_) {}

    const loadedSet = new Set();
    const tryMarkLoaded = (uid) => {
      loadedSet.add(uid);
      if (loadedSet.size >= friends.length) setLoaded(true);
    };

    const unsubs = friends.map((friend) => {
      const cid = chatId(myUid, friend.uid);
      const readDocRef = doc(db, 'chatReads', `${cid}_${myUid}`);
      const msgsRef = collection(db, 'chats', cid, 'messages');

      let lastReadSeconds = 0;
      let latestMsgData = null;

      const updateUnread = () => {
        if (!latestMsgData) return;
        const msgSeconds = latestMsgData.createdAt?.seconds || 0;
        setLastMsg((prev) => ({ ...prev, [friend.uid]: msgSeconds }));
        const isFromFriend = latestMsgData.senderUid === friend.uid;
        const isAfterRead = msgSeconds > lastReadSeconds;
        setUnread((prev) => ({ ...prev, [friend.uid]: isFromFriend && isAfterRead }));
      };

      const unsubRead = onSnapshot(readDocRef, (snap) => {
        lastReadSeconds = snap.exists() ? (snap.data().lastRead?.seconds || 0) : 0;
        updateUnread();
      });

      const q = query(msgsRef, orderBy('createdAt', 'desc'), limit(1));
      const unsubMsg = onSnapshot(q, (snap) => {
        latestMsgData = snap.empty ? null : snap.docs[0].data();
        updateUnread();
        tryMarkLoaded(friend.uid); // mark this friend as loaded on first snapshot
      });

      return () => { unsubRead(); unsubMsg(); };
    });

    return () => unsubs.forEach((u) => u());
  }, [myUid, friendUidKey]); // eslint-disable-line react-hooks/exhaustive-deps

  return { unread, lastMsg, loaded };
};

/**
 * Call this when user opens a chat — stamps current time as lastRead.
 */
export const markChatAsRead = async (myUid, friendUid) => {
  const cid = chatId(myUid, friendUid);
  await setDoc(
    doc(db, 'chatReads', `${cid}_${myUid}`),
    { lastRead: serverTimestamp() },
    { merge: true }
  );
};
