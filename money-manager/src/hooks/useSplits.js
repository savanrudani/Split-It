import { useState, useEffect, useMemo } from 'react';
import { collection, onSnapshot, query, where } from 'firebase/firestore';
import { db } from '../firebase';
import { chatId } from './useFirestore';

/** Real-time splits for a specific month/year (filtered JS-side, no composite index needed) */
export const useMySplits = (uid, month, year) => {
  const [allSplits, setAllSplits] = useState([]);
  const [loading, setLoading]     = useState(true);

  useEffect(() => {
    if (!uid) return;
    setAllSplits([]);
    setLoading(true);

    // ── Cache-first: render instantly from localStorage ───────────────────────
    try {
      const cachedStr = localStorage.getItem(`splits_${uid}`);
      if (cachedStr) {
        const cached = JSON.parse(cachedStr);
        if (cached.length > 0) {
          setAllSplits(cached);
          setLoading(false);
        }
      }
    } catch (_) {}

    // Simple single-field query — no composite index required
    const q = query(
      collection(db, 'splits'),
      where('participants', 'array-contains', uid)
    );

    const unsub = onSnapshot(q, (snap) => {
      const docs = snap.docs
        .map((d) => ({ id: d.id, ...d.data() }))
        .filter((s) => !(s.hiddenFor || []).includes(uid))
        .sort((a, b) => (b.createdAt?.seconds || 0) - (a.createdAt?.seconds || 0));
      setAllSplits(docs);
      try { localStorage.setItem(`splits_${uid}`, JSON.stringify(docs)); } catch (_) {}
      setLoading(false);
    }, (err) => {
      console.error('useMySplits error:', err);
      setLoading(false);
    });

    return unsub;
  }, [uid]);

  // Filter to selected month/year in JS
  const splits = useMemo(() => {
    if (month == null || year == null) return allSplits;
    return allSplits.filter((s) => {
      const d = s.createdAt?.toDate ? s.createdAt.toDate() : s.createdAt ? new Date(s.createdAt) : null;
      return d && d.getMonth() === month && d.getFullYear() === year;
    });
  }, [allSplits, month, year]);

  return [splits, loading];
};

/** Real-time expenses (splits + custom) for a specific month/year (JS-side filtered) */
export const useMyExpenses = (uid, month, year) => {
  const [allExpenses, setAllExpenses] = useState([]);
  const [loading, setLoading]         = useState(true);

  useEffect(() => {
    if (!uid) return;
    setAllExpenses([]);
    setLoading(true);

    // ── Cache-first: render instantly from localStorage ───────────────────────
    try {
      const cachedStr = localStorage.getItem(`expenses_${uid}`);
      if (cachedStr) {
        const cached = JSON.parse(cachedStr);
        if (cached.length > 0) {
          setAllExpenses(cached);
          setLoading(false);
        }
      }
    } catch (_) {}

    let splitDocs  = [];
    let customDocs = [];
    let splitLoaded  = false;
    let customLoaded = false;

    const merge = () => {
      if (!splitLoaded || !customLoaded) return;
      const all = [...splitDocs, ...customDocs]
        .sort((a, b) => (b.createdAt?.seconds || 0) - (a.createdAt?.seconds || 0));
      setAllExpenses(all);
      try { localStorage.setItem(`expenses_${uid}`, JSON.stringify(all)); } catch (_) {}
      setLoading(false);
    };

    const q1 = query(collection(db, 'splits'), where('participants', 'array-contains', uid));
    const unsub1 = onSnapshot(q1, (snap) => {
      splitDocs = snap.docs
        .map((d) => {
          const data = d.data();
          return { id: d.id, ...data, myShare: data.splitDetails?.[uid] || 0 };
        })
        .filter((d) => d.myShare > 0
          && !(d.hiddenFor || []).includes(uid)
          && !(d.hiddenForExpenses || []).includes(uid));
      splitLoaded = true;
      merge();
    }, () => { splitLoaded = true; merge(); });

    const q2 = query(collection(db, 'customExpenses'), where('uid', '==', uid));
    const unsub2 = onSnapshot(q2, (snap) => {
      customDocs = snap.docs.map((d) => ({ id: d.id, ...d.data() }));
      customLoaded = true;
      merge();
    }, () => { customLoaded = true; merge(); });

    return () => { unsub1(); unsub2(); };
  }, [uid]);

  // Filter to selected month/year in JS
  const expenses = useMemo(() => {
    if (month == null || year == null) return allExpenses;
    return allExpenses.filter((e) => {
      const d = e.createdAt?.toDate ? e.createdAt.toDate() : e.createdAt ? new Date(e.createdAt) : null;
      return d && d.getMonth() === month && d.getFullYear() === year;
    });
  }, [allExpenses, month, year]);

  return [expenses, loading];
};

/** Sum of all expenses for the selected year — reuses allExpenses from the same listener */
export const useYearlyExpenseTotal = (uid, year) => {
  const [allExpenses, setAllExpenses] = useState([]);

  useEffect(() => {
    if (!uid) return;

    let splitDocs  = [];
    let customDocs = [];
    let splitLoaded  = false;
    let customLoaded = false;

    const merge = () => {
      if (!splitLoaded || !customLoaded) return;
      const all = [...splitDocs, ...customDocs];
      setAllExpenses(all);
    };

    const q1 = query(collection(db, 'splits'), where('participants', 'array-contains', uid));
    const unsub1 = onSnapshot(q1, (snap) => {
      splitDocs = snap.docs
        .map((d) => { const data = d.data(); return { id: d.id, ...data, myShare: data.splitDetails?.[uid] || 0 }; })
        .filter((d) => d.myShare > 0 && !(d.hiddenFor || []).includes(uid) && !(d.hiddenForExpenses || []).includes(uid));
      splitLoaded = true;
      merge();
    }, () => { splitLoaded = true; merge(); });

    const q2 = query(collection(db, 'customExpenses'), where('uid', '==', uid));
    const unsub2 = onSnapshot(q2, (snap) => {
      customDocs = snap.docs.map((d) => ({ id: d.id, ...d.data() }));
      customLoaded = true;
      merge();
    }, () => { customLoaded = true; merge(); });

    return () => { unsub1(); unsub2(); };
  }, [uid]);

  const yearTotal = useMemo(() => {
    return allExpenses
      .filter((e) => {
        const d = e.createdAt?.toDate ? e.createdAt.toDate() : e.createdAt ? new Date(e.createdAt) : null;
        return d && d.getFullYear() === year;
      })
      .reduce((s, e) => s + (e.myShare || 0), 0);
  }, [allExpenses, year]);

  return yearTotal;
};


/** Real-time list of verified payments involving this user */
export const useTransactions = (uid, friends) => {
  const [txns, setTxns] = useState([]);
  const [loading, setLoading] = useState(true);

  // Stable key — only re-subscribe when friend UIDs change, not on every profile update
  const friendUidKey = useMemo(() => (friends || []).map(f => f.uid).sort().join(','), [friends]);

  useEffect(() => {
    if (!uid || !friends || friends.length === 0) return;

    // ── Cache-first: render instantly from localStorage ───────────────────────
    try {
      const cachedStr = localStorage.getItem(`txns_${uid}`);
      if (cachedStr) {
        const cached = JSON.parse(cachedStr);
        if (cached.length > 0) {
          setTxns(cached);
          setLoading(false);
        }
      }
    } catch (_) {}

    const unsubs = [];
    const allTxns = {};

    friends.forEach((friend) => {
      const cid = chatId(uid, friend.uid);
      const q = query(
        collection(db, 'chats', cid, 'messages'),
        where('type', '==', 'payment')
      );
      const unsub = onSnapshot(q, (snap) => {
        allTxns[friend.uid] = snap.docs.map((d) => ({
          id: d.id, friendName: friend.name, friendUid: friend.uid, ...d.data()
        }));
        const flat = Object.values(allTxns).flat()
          .sort((a, b) => (b.createdAt?.seconds || 0) - (a.createdAt?.seconds || 0));
        setTxns(flat);
        try { localStorage.setItem(`txns_${uid}`, JSON.stringify(flat)); } catch (_) {}
        setLoading(false);
      });
      unsubs.push(unsub);
    });

    return () => unsubs.forEach((u) => u());
  }, [uid, friendUidKey]); // eslint-disable-line react-hooks/exhaustive-deps

  return [txns, loading];
};
