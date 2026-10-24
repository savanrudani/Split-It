import { useState, useEffect, useRef, useCallback } from 'react';
import {
  collection, addDoc, onSnapshot, updateDoc, deleteDoc,
  query, orderBy, limitToLast, getDocs, endBefore,
  serverTimestamp, doc, setDoc
} from 'firebase/firestore';
import { db } from '../firebase';
import { chatId } from './useFirestore';

const PAGE_SIZE = 20; // load 20 messages at a time (initial + each older page)

const useChat = (myUid, friendUid) => {
  const [messages, setMessages]         = useState([]);
  const [loading, setLoading]           = useState(true);
  const [hasMore, setHasMore]           = useState(false);
  const [loadingOlder, setLoadingOlder] = useState(false);
  const [reconnectTrigger, setReconnectTrigger] = useState(0);

  const cid = myUid && friendUid ? chatId(myUid, friendUid) : null;

  // Snapshot of the oldest Firestore document currently shown — pagination cursor
  const oldestDocRef = useRef(null);
  // All older-page messages accumulated (prepended before the live window)
  const olderMsgs = useRef([]);

  // Synchronously reset state during render when switching chats to prevent 
  // flashing the previous friend's messages before useEffect runs.
  const [activeCid, setActiveCid] = useState(cid);
  if (cid !== activeCid) {
    setActiveCid(cid);
    olderMsgs.current = [];
    oldestDocRef.current = null;
    setMessages([]);
    setHasMore(false);
    setLoading(true);
  }

  // Force reconnect when app wakes up from background or network reconnects
  useEffect(() => {
    const handleWakeUp = () => {
      if (document.visibilityState === 'visible') {
        setReconnectTrigger(prev => prev + 1);
      }
    };
    window.addEventListener('visibilitychange', handleWakeUp);
    window.addEventListener('online', handleWakeUp);
    return () => {
      window.removeEventListener('visibilitychange', handleWakeUp);
      window.removeEventListener('online', handleWakeUp);
    };
  }, []);

  useEffect(() => {
    if (!cid) return;

    // ── Cache-first: render instantly from localStorage ───────────────────────
    try {
      const cachedStr = localStorage.getItem(`chat_${cid}`);
      if (cachedStr) {
        const cached = JSON.parse(cachedStr);
        if (cached.length > 0) {
          setMessages(cached);
          setLoading(false);
        }
      }
    } catch (_) {}

    // Live subscription — last 50 messages (all types), real-time
    const q = query(
      collection(db, 'chats', cid, 'messages'),
      orderBy('createdAt', 'asc'),
      limitToLast(PAGE_SIZE)
    );

    const unsub = onSnapshot(q, (snap) => {
      const recent = snap.docs
        .map((d) => ({ id: d.id, ...d.data() }))
        .filter((m) => !m.deletedFor?.includes(myUid));

      // Save oldest visible doc as the cursor for "load older"
      if (snap.docs.length > 0) {
        oldestDocRef.current = snap.docs[0];
      }

      // If we got exactly PAGE_SIZE there are likely older messages
      if (snap.docs.length >= PAGE_SIZE) setHasMore(true);

      // Deduplicate: older pages prepended, then recent window
      const olderIds = new Set(olderMsgs.current.map(m => m.id));
      const freshRecent = recent.filter(m => !olderIds.has(m.id));
      const nextMessages = [...olderMsgs.current, ...freshRecent];
      setMessages(nextMessages);
      try { localStorage.setItem(`chat_${cid}`, JSON.stringify(nextMessages.slice(-PAGE_SIZE))); } catch (_) {}
      setLoading(false);
    });

    return unsub;
  }, [cid, myUid, reconnectTrigger]);

  // Called when user taps "↑ Load older messages"
  const loadOlder = useCallback(async () => {
    if (!cid || loadingOlder || !hasMore || !oldestDocRef.current) return;
    setLoadingOlder(true);
    try {
      // Fetch 50 messages strictly before the current oldest
      const q = query(
        collection(db, 'chats', cid, 'messages'),
        orderBy('createdAt', 'asc'),
        endBefore(oldestDocRef.current),
        limitToLast(PAGE_SIZE)
      );

      const snap = await getDocs(q);
      if (snap.empty) { setHasMore(false); return; }

      const batch = snap.docs
        .map((d) => ({ id: d.id, ...d.data() }))
        .filter((m) => !m.deletedFor?.includes(myUid));

      // Prepend to accumulated older messages and update cursor
      olderMsgs.current  = [...batch, ...olderMsgs.current];
      oldestDocRef.current = snap.docs[0]; // new oldest = first of this batch

      if (snap.docs.length < PAGE_SIZE) setHasMore(false);

      setMessages(prev => {
        const existingIds = new Set(batch.map(m => m.id));
        return [...batch, ...prev.filter(m => !existingIds.has(m.id))];
      });
    } finally {
      setLoadingOlder(false);
    }
  }, [cid, myUid, loadingOlder, hasMore]);

  const sendMessage = async (msg) => {
    if (!cid) return;

    // 1. Generate a new document reference so we know the ID instantly
    const newDocRef = doc(collection(db, 'chats', cid, 'messages'));

    // 2. Optimistically update the UI instantly (0ms delay)
    const optimisticMsg = {
      ...msg,
      id: newDocRef.id,
      createdAt: new Date(), // Fake local timestamp so it renders at the bottom instantly
      isOptimistic: true     // Optional flag to style it as "sending..."
    };
    
    // Instantly show the message on screen before the server even responds
    setMessages(prev => [...prev, optimisticMsg]);

    // 3. Send to server and await it (as requested)
    await setDoc(newDocRef, {
      ...msg,
      createdAt: serverTimestamp(),
    });
  };

  const updateMessage = async (msgId, updates) => {
    if (!cid) return;
    await updateDoc(doc(db, 'chats', cid, 'messages', msgId), updates);
  };

  const deleteMessage = async (msgId) => {
    if (!cid) return;
    await deleteDoc(doc(db, 'chats', cid, 'messages', msgId));
  };

  const deleteForMe = async (msgId, uid) => {
    if (!cid) return;
    const { arrayUnion } = await import('firebase/firestore');
    await updateDoc(doc(db, 'chats', cid, 'messages', msgId), {
      deletedFor: arrayUnion(uid),
    });
  };

  return [messages, sendMessage, loading, updateMessage, deleteMessage, deleteForMe, hasMore, loadOlder, loadingOlder];
};

export default useChat;

