import React, { useState, useRef, useEffect, useLayoutEffect, useCallback } from 'react';
import { createPortal } from 'react-dom';
import { doc, onSnapshot } from 'firebase/firestore';
import { db } from '../../firebase';
import { chatId } from '../../hooks/useFirestore';
import SplitModal from '../SplitModal/SplitModal';
import './Chat.css';

const avatarColor = (name) => {
    const colors = ['#667eea', '#f093fb', '#f5576c', '#4facfe', '#43e97b', '#fa709a', '#a18cd1', '#fda085'];
    return colors[(name?.charCodeAt(0) || 0) % colors.length];
};

const UPI_APP_META = {
    'com.google.android.apps.nbu.paisa.user': {
        label: 'GPay',
        iconUrl: './icons/gpay.png'
    },
    'com.phonepe.app': {
        label: 'PhonePe',
        iconUrl: './icons/phonepe.png'
    },
    'net.one97.paytm': {
        label: 'Paytm',
        iconUrl: './icons/paytm.png'
    },
    'in.org.npci.upiapp': {
        label: 'BHIM',
        iconUrl: './icons/bhim.png'
    },
    'com.amazon.mShop.android.shopping': {
        label: 'Amazon',
        iconUrl: './icons/amazonpay.png'
    },
    'com.fampay.in': {
        label: 'FamPay',
        iconUrl: './icons/fampay.png'
    },
};

const FriendAvatar = ({ friend, size = 42 }) => {
    const [imgErr, setImgErr] = useState(false);
    const src = friend.photo && !imgErr ? friend.photo : null;
    if (src) {
        return <img src={src} alt={friend.name} className="chat-avatar-img"
            style={{ width: size, height: size }}
            referrerPolicy="no-referrer"
            onError={() => setImgErr(true)} />;
    }
    return (
        <div className="chat-avatar" style={{ background: avatarColor(friend.name), width: size, height: size }}>
            {friend.name?.charAt(0)?.toUpperCase()}
        </div>
    );
};

const useLongPress = (onLongPress) => {
    const timer = useRef(null);
    const start = (e) => {
        e.preventDefault();
        timer.current = setTimeout(() => onLongPress(), 600);
    };
    const cancel = () => { clearTimeout(timer.current); };
    return { onMouseDown: start, onMouseUp: cancel, onMouseLeave: cancel, onTouchStart: start, onTouchEnd: cancel };
};

const DeleteMenu = ({ onDeleteForMe, onDeleteForAll, canDeleteForAll = true, canDeleteForMe = true, label = '', children }) => {
    const [show, setShow] = useState(false);
    const [confirm, setConfirm] = useState(null); // 'me' | 'all'
    const [busy, setBusy] = useState(false);
    const [menuPos, setMenuPos] = useState({ top: 0, left: 0, right: 'auto' });
    const wrapRef = useRef(null);
    const lp = useLongPress(() => {
        if (wrapRef.current) {
            const rect = wrapRef.current.getBoundingClientRect();
            const menuH = (canDeleteForMe ? 1 : 0) + (canDeleteForAll ? 1 : 0);
            const estimatedH = menuH * 48 + 8;
            const spaceBelow = window.innerHeight - rect.bottom;
            const top = spaceBelow >= estimatedH
                ? rect.bottom + 6
                : rect.top - estimatedH - 6;
            const isMe = wrapRef.current.closest('.msg-row.me');
            setMenuPos(isMe
                ? { top, right: window.innerWidth - rect.right, left: 'auto' }
                : { top, left: rect.left, right: 'auto' }
            );
        }
        setShow(true);
    });

    useEffect(() => {
        if (!show || confirm) return;
        const dismiss = (e) => {
            if (e.target.closest?.('.delete-menu-sheet')) return;
            setShow(false);
        };
        document.addEventListener('touchstart', dismiss, { once: true });
        document.addEventListener('mousedown', dismiss, { once: true });
        return () => {
            document.removeEventListener('touchstart', dismiss);
            document.removeEventListener('mousedown', dismiss);
        };
    }, [show, confirm]);

    const handleConfirm = async () => {
        if (busy) return;
        setBusy(true);
        try {
            if (confirm === 'me') await onDeleteForMe();
            else if (confirm === 'all') await onDeleteForAll();
        } finally {
            setBusy(false);
            setShow(false);
            setConfirm(null);
        }
    };

    return (
        <div className="msg-deletable" ref={wrapRef} {...lp}>
            {children}

            {/* Options sheet — small positioned popup */}
            {show && !confirm && createPortal(
                <div
                    className="delete-menu-sheet"
                    style={{ top: menuPos.top, left: menuPos.left, right: menuPos.right }}
                    onMouseDown={(e) => e.stopPropagation()}
                    onTouchStart={(e) => e.stopPropagation()}
                >
                    {canDeleteForMe && (
                        <button className="del-option del-for-me" onClick={() => setConfirm('me')}>
                            🙈 Delete for me
                        </button>
                    )}
                    {canDeleteForAll && (
                        <button className="del-option del-for-all" onClick={() => setConfirm('all')}>
                            🗑 Delete for everyone
                        </button>
                    )}
                </div>,
                document.body
            )}

            {/* Confirmation — centered overlay modal */}
            {confirm && createPortal(
                <div className="del-confirm-overlay" onMouseDown={() => { if (!busy) { setConfirm(null); setShow(false); } }}
                    onTouchStart={() => { if (!busy) { setConfirm(null); setShow(false); } }}>
                    <div className="del-confirm-modal" onMouseDown={(e) => e.stopPropagation()} onTouchStart={(e) => e.stopPropagation()}>
                        <div className="del-confirm-icon">🗑️</div>
                        <div className="del-confirm-title">
                            {confirm === 'all' ? 'Delete for everyone?' : 'Delete for me?'}
                        </div>
                        {label ? <div className="del-confirm-label">"{label}"</div> : null}
                        <div className="del-confirm-sub">This action cannot be undone.</div>
                        <div className="del-confirm-actions">
                            <button className="del-confirm-cancel" disabled={busy} onClick={() => { setConfirm(null); setShow(false); }}>Cancel</button>
                            <button className="del-confirm-ok" disabled={busy} onClick={handleConfirm}
                                style={busy ? { opacity: 0.7, cursor: 'not-allowed' } : {}}>
                                {busy
                                    ? <span style={{ display: 'flex', alignItems: 'center', gap: 5 }}>
                                        <span style={{ width: 12, height: 12, border: '2px solid rgba(255,255,255,0.4)', borderTopColor: 'white', borderRadius: '50%', display: 'inline-block', animation: 'spin 0.6s linear infinite' }} />
                                        Deleting…
                                    </span>
                                    : 'Delete'
                                }
                            </button>
                        </div>
                    </div>
                </div>,
                document.body
            )}
        </div>
    );
};

const MsgTick = ({ status }) => {
    if (!status || status === 'sending') return null;
    if (status === 'seen') return <span className="tick-seen">✓✓</span>;
    return <span className="tick-sent">✓</span>;
};

const Chat = ({ user, friend, onBack, messages, loading, sendMessage, balance,
    onPaymentRequest, onPaymentPending, onPaymentDone, onPaymentDispute,
    onCashSettle, onDeleteMessage, onDeleteSplit, onEditSplit, friends = [],
    onPayInitiated, onMoneyRequest, onDeleteMoneyRequest, onUpdateProfile, processing = false,
    hasMore = false, loadOlder, loadingOlder = false }) => {

    const [text, setText] = useState('');
    const [showMsgInput, setShowMsgInput] = useState(false);
    const [partialAmount, setPartialAmount] = useState('');
    const [showPartialInput, setShowPartialInput] = useState(false);
    const [showRequestInput, setShowRequestInput] = useState(false);
    const [requestAmount, setRequestAmount] = useState('');
    const [requestNote, setRequestNote] = useState('');
    const [showCashModal, setShowCashModal] = useState(false);
    const [cashAmount, setCashAmount] = useState('');
    const [toast, setToast] = useState(null);
    const [editSplit, setEditSplit] = useState(null);
    const [deleteConfirm, setDeleteConfirm] = useState(null);
    const [requestDisabled, setRequestDisabled] = useState(false);
    const [payDisabled, setPayDisabled] = useState(false);
    const [friendLastRead, setFriendLastRead] = useState(0);

    // Delete-request flow: { msg, type: 'split'|'moneyRequest' }
    const [deleteReqTarget, setDeleteReqTarget] = useState(null);
    const [deleteReqReason, setDeleteReqReason] = useState('');

    // Payment App Picker State
    const [showAppPicker, setShowAppPicker] = useState(false);
    const [showManualPay, setShowManualPay] = useState(false);
    const [pickerAmount, setPickerAmount] = useState(0);
    const [installedApps, setInstalledApps] = useState([]);

    const msgInputRef = useRef(null);

    // Load installed UPI apps from Flutter for the picker
    useEffect(() => {
        if (typeof window.Android === 'undefined') return;
        window.onUPIApps = (json) => {
            try {
                const apps = JSON.parse(json);
                const allowedApps = apps.filter(a => a.package === 'com.google.android.apps.nbu.paisa.user' || a.package === 'com.fampay.in');
                setInstalledApps(allowedApps);
            } catch (_) { }
        };
        window.Android.postMessage('getInstalledUPIApps');
    }, []);

    useEffect(() => {
        if (!user?.uid || !friend?.uid) return;
        const cid = chatId(user.uid, friend.uid);
        const ref = doc(db, 'chatReads', `${cid}_${friend.uid}`);
        const unsub = onSnapshot(ref, (snap) => {
            setFriendLastRead(snap.exists() ? (snap.data().lastRead?.seconds || 0) : 0);
        });
        return unsub;
    }, [user?.uid, friend?.uid]);

    const friendRef = useRef(friend);
    useEffect(() => {
        friendRef.current = friend;
        initialScrollDone.current = false; // reset on friend change
        chatOpenedAt.current = Date.now(); // reset timer on friend change
    }, [friend]);

    const bottomRef = useRef(null);
    const chatBodyRef = useRef(null);         // ref on the scrollable messages container
    const initialScrollDone = useRef(false);
    const sentinelRef = useRef(null);         // top-of-chat sentinel for auto-load-older
    const savedScrollHeight = useRef(null);   // scroll anchor for load-older
    const chatOpenedAt = useRef(Date.now());

    const showToast = (msg) => { setToast(msg); setTimeout(() => setToast(null), 3000); };

    // Scroll to bottom on initial load (instant) and on NEW incoming messages (smooth).
    // Skip entirely when load-older is in progress — we'll anchor scroll instead.
    useLayoutEffect(() => {
        if (!messages.length || savedScrollHeight.current) return; // skip during load-older
        
        const chatBody = chatBodyRef.current;
        if (!chatBody) return;

        // If the chat was opened recently, or switching friends, force INSTANT snap
        const isJustOpened = Date.now() - chatOpenedAt.current < 2000;

        if (!initialScrollDone.current || isJustOpened) {
            // Snap to bottom immediately. No animation.
            chatBody.scrollTop = chatBody.scrollHeight;
            // Mark initial scroll as done only once we have actual messages
            if (messages.length > 0) {
                initialScrollDone.current = true;
            }
        } else {
            // Normal behavior for new messages arriving while looking at the chat
            const isNearBottom = chatBody.scrollHeight - chatBody.scrollTop - chatBody.clientHeight < 500;
            if (isNearBottom) {
                bottomRef.current?.scrollIntoView({ behavior: 'smooth' });
            }
        }
    }, [messages, loading]);

    // After older messages are prepended, restore scroll so user stays in place.
    useLayoutEffect(() => {
        if (savedScrollHeight.current === null) return;
        const container = chatBodyRef.current;
        if (!container) return;
        const newScrollHeight = container.scrollHeight;
        container.scrollTop = newScrollHeight - savedScrollHeight.current;
        savedScrollHeight.current = null;
    }, [messages]);

    // Auto-load older when user scrolls to the top (IntersectionObserver on sentinel)
    useEffect(() => {
        if (!sentinelRef.current || !hasMore || loadingOlder) return;
        const observer = new IntersectionObserver(
            (entries) => {
                if (entries[0].isIntersecting && hasMore && !loadingOlder) {
                    // Save current scroll height BEFORE prepending so we can restore position
                    savedScrollHeight.current = chatBodyRef.current?.scrollHeight || 0;
                    loadOlder();
                }
            },
            { threshold: 0.1 }
        );
        observer.observe(sentinelRef.current);
        return () => observer.disconnect();
    }, [hasMore, loadingOlder, loadOlder]);

    // Focus message input when opened
    useEffect(() => {
        if (showMsgInput) setTimeout(() => msgInputRef.current?.focus(), 50);
    }, [showMsgInput]);

    // Close message popup when clicking outside (request/partial are modals, handled separately)
    useEffect(() => {
        if (!showMsgInput) return;
        const dismiss = (e) => {
            if (e.target.closest?.('.chat-action-popup') || e.target.closest?.('.chat-action-bar')) return;
            setShowMsgInput(false);
        };
        document.addEventListener('mousedown', dismiss);
        document.addEventListener('touchstart', dismiss);
        return () => {
            document.removeEventListener('mousedown', dismiss);
            document.removeEventListener('touchstart', dismiss);
        };
    }, [showMsgInput]);

    const iOwe = balance < -0.01;
    const friendOwes = balance > 0.01;
    const owedAmount = Math.abs(balance);

    const hasPendingPayment = messages.some(
        (m) => m.type === 'pendingPayment' && m.senderUid === user.uid && !m.disputed
    );

    const getReminderState = () => {
        try {
            const key = `remind_${user.uid}_${friend.uid}`;
            return JSON.parse(localStorage.getItem(key) || '{"times":[]}');
        } catch { return { times: [] }; }
    };
    const canSendReminder = () => {
        const now = Date.now();
        const todayStart = new Date(); todayStart.setHours(0, 0, 0, 0);
        const state = getReminderState();
        const todayTimes = state.times.filter(t => t >= todayStart.getTime());
        if (todayTimes.length >= 2) return { ok: false, reason: 'Max 2 reminders per day reached.' };
        if (todayTimes.length > 0) {
            const lastTime = Math.max(...todayTimes);
            const minsGap = (now - lastTime) / (1000 * 60);
            if (minsGap < 30) {
                const nextIn = Math.ceil(30 - minsGap);
                return { ok: false, reason: `Next reminder available in ~${nextIn} min.` };
            }
        }
        return { ok: true };
    };
    const recordReminder = () => {
        const key = `remind_${user.uid}_${friend.uid}`;
        const state = getReminderState();
        const todayStart = new Date(); todayStart.setHours(0, 0, 0, 0);
        const todayTimes = state.times.filter(t => t >= todayStart.getTime());
        localStorage.setItem(key, JSON.stringify({ times: [...todayTimes, Date.now()] }));
    };

    const isBusy = useRef(false);

    const handleSend = async () => {
        if (!text.trim() || isBusy.current) return;
        isBusy.current = true;
        try {
            await sendMessage({ type: 'text', senderUid: user.uid, senderName: user.name, text: text.trim() });
            setText('');
            setShowMsgInput(false);
        } finally { isBusy.current = false; }
    };

    const handlePay = useCallback((amount) => {
        const upi = friend.upi || friend.upiIds?.find((u) => u.active)?.id || '';
        if (!upi) { showToast(`${friend.name} has no UPI ID set.`); return; }

        setPickerAmount(amount);

        if (installedApps.length === 0) {
            setShowManualPay(true);
        } else {
            setShowAppPicker(true);
        }
        // eslint-disable-next-line react-hooks/exhaustive-deps
    }, [friend, installedApps]);

    const proceedWithPaymentApp = (amount, upi, targetPackage) => {
        setPayDisabled(true);
        setTimeout(() => setPayDisabled(false), 2000);

        const upiUrl = `upi://pay?pa=${encodeURIComponent(upi)}&pn=${encodeURIComponent(friend.name)}&am=${amount.toFixed(2)}&cu=INR&tn=SplitPay&tr=TXN_${Date.now()}`;
        import('qrcode').then(({ default: QRCode }) => {
            QRCode.toDataURL(upiUrl, { width: 400, margin: 2, color: { dark: '#1a1a2e', light: '#ffffff' } })
                .then((dataUrl) => {
                    setShowPartialInput(false);
                    setPartialAmount('');
                    onPayInitiated({ amount, friendUid: friend.uid, friendName: friend.name });
                    if (typeof window.Android !== 'undefined') {
                        friendRef.current._pendingPayAmount = amount;
                        const base64 = dataUrl.split(',')[1];
                        if (targetPackage) {
                            window.Android.postMessage(`shareQRToApp|${targetPackage}|${base64}|Pay ₹${amount.toFixed(2)} to ${friend.name} via UPI`);
                        } else {
                            window.Android.postMessage(`shareImage|${base64}|Pay ₹${amount.toFixed(2)} to ${friend.name} via UPI`);
                        }
                    }
                });
        });
    };

    const onAppPickerSelect = async (pkg) => {
        setShowAppPicker(false);
        const upi = friend.upi || friend.upiIds?.find((u) => u.active)?.id || '';
        proceedWithPaymentApp(pickerAmount, upi, pkg);
    };

    const handleManualConfirm = () => {
        if (payDisabled) return;
        setPayDisabled(true);
        onPayInitiated({ amount: pickerAmount, friendUid: friend.uid, friendName: friend.name, isManual: true });
        setShowManualPay(false);
        setShowPartialInput(false);
        setPartialAmount('');
        setTimeout(() => {
            setPayDisabled(false);
        }, 150);
    };

    const handlePartialPay = () => {
        const amt = parseFloat(partialAmount);
        if (!amt || amt <= 0) return;
        handlePay(amt);
    };

    const handleRemind = async () => {
        if (!friendOwes || isBusy.current) return;
        const check = canSendReminder();
        if (!check.ok) { showToast(check.reason); return; }
        isBusy.current = true;
        try {
            await onPaymentRequest(friend, owedAmount);
            recordReminder();
            showToast(`Reminder sent to ${friend.name} 🔔`);
        } finally { isBusy.current = false; }
    };

    const handleRequest = async () => {
        const amt = parseFloat(requestAmount);
        if (!amt || amt <= 0) return;
        if (requestDisabled || isBusy.current) { showToast('Please wait 5 seconds before sending another request.'); return; }
        isBusy.current = true;
        try {
            await onMoneyRequest(friend, amt, requestNote.trim());
            setRequestAmount('');
            setRequestNote('');
            setShowRequestInput(false);
            setRequestDisabled(true);
            setTimeout(() => setRequestDisabled(false), 5000);
        } finally { isBusy.current = false; }
    };

    const handleCashSettle = async () => {
        const amt = parseFloat(cashAmount);
        if (!amt || amt <= 0 || isBusy.current) return;
        isBusy.current = true;
        try {
            await onCashSettle(friend, amt);
            setShowCashModal(false);
            setCashAmount('');
        } finally { isBusy.current = false; }
    };

    // Send a delete request to the creator of a split or money request
    const handleSendDeleteRequest = async () => {
        if (!deleteReqReason.trim() || isBusy.current) return;
        isBusy.current = true;
        try {
            await sendMessage({
                type: 'deleteRequest',
                senderUid: user.uid,
                senderName: user.name,
                targetMsgId: deleteReqTarget.msg.id,
                targetType: deleteReqTarget.type,
                targetLabel: deleteReqTarget.msg.splitName || `₹${Number(deleteReqTarget.msg.amount || 0).toFixed(2)} request`,
                reason: deleteReqReason.trim(),
                status: 'pending',
            });
            setDeleteReqTarget(null);
            setDeleteReqReason('');
        } finally { isBusy.current = false; }
    };

    // Creator approves the delete request
    const handleApproveDeleteRequest = async (reqMsg) => {
        if (isBusy.current) return;
        isBusy.current = true;
        try {
            const original = messages.find((m) => m.id === reqMsg.targetMsgId);
            if (original) {
                if (reqMsg.targetType === 'split') await onDeleteSplit(original);
                else if (reqMsg.targetType === 'moneyRequest') await onDeleteMoneyRequest(original, 'all');
            }
            await sendMessage({
                type: 'deleteRequestDeclined',
                senderUid: user.uid,
                senderName: user.name,
                targetLabel: reqMsg.targetLabel,
                approved: true,
                text: `${user.name} approved the delete request for "${reqMsg.targetLabel}"`,
            });
            await onDeleteMessage(reqMsg.id, 'all');
        } finally { isBusy.current = false; }
    };

    // Creator declines the delete request
    const handleDeclineDeleteRequest = async (reqMsg) => {
        if (isBusy.current) return;
        isBusy.current = true;
        try {
            await sendMessage({
                type: 'deleteRequestDeclined',
                senderUid: user.uid,
                senderName: user.name,
                targetLabel: reqMsg.targetLabel,
                approved: false,
                text: `${user.name} declined the delete request for "${reqMsg.targetLabel}"`,
            });
            await onDeleteMessage(reqMsg.id, 'all');
        } finally { isBusy.current = false; }
    };

    // eslint-disable-next-line no-unused-vars
    const balanceLabel = friendOwes
        ? `to take ₹${owedAmount.toFixed(2)}`
        : iOwe ? `to pay ₹${owedAmount.toFixed(2)}` : 'settled up ✓';

    const getDateLabel = (ts) => {
        if (!ts) return null;
        const d = ts.toDate ? ts.toDate() : new Date(ts);
        const now = new Date();
        const today = new Date(now.getFullYear(), now.getMonth(), now.getDate());
        const yesterday = new Date(today - 86400000);
        const msgDay = new Date(d.getFullYear(), d.getMonth(), d.getDate());
        if (msgDay.getTime() === today.getTime()) return 'Today';
        if (msgDay.getTime() === yesterday.getTime()) return 'Yesterday';
        return d.toLocaleDateString('en-IN', { day: 'numeric', month: 'long', year: 'numeric' });
    };

    const formatTime = (ts) => {
        if (!ts) return '';
        const d = ts.toDate ? ts.toDate() : new Date(ts);
        return d.toLocaleTimeString('en-IN', { hour: '2-digit', minute: '2-digit', hour12: true });
    };

    const getMsgStatus = (msg) => {
        if (msg.senderUid !== user.uid) return null;
        const msgSec = msg.createdAt?.seconds || 0;
        if (!msgSec) return 'sending';
        return msgSec <= friendLastRead ? 'seen' : 'sent';
    };

    const messagesWithSeparators = [];
    let lastLabel = null;
    for (const msg of messages) {
        const label = getDateLabel(msg.createdAt);
        if (label && label !== lastLabel) {
            messagesWithSeparators.push({ type: '__date__', label, id: `date_${label}` });
            lastLabel = label;
        }
        messagesWithSeparators.push(msg);
    }

    return (
        <div className="chat-container">
            <div className="chat-header">
                <button className="back-btn" onClick={onBack}>←</button>
                <FriendAvatar friend={friend} />
                <div className="chat-header-info">
                    <div className="chat-friend-name">{friend.name}</div>
                </div>
                {friendOwes && (
                    <button className="cash-settle-btn" onClick={() => { setCashAmount(''); setShowCashModal(true); }}>
                        💵 Cash
                    </button>
                )}
            </div>

            <div className={`pending-bar ${!iOwe && !friendOwes ? 'settled' : iOwe ? 'orange' : 'green'}`}>
                <span className="pending-bar-label">{!iOwe && !friendOwes ? 'Settled' : iOwe ? 'To Pay' : 'To Take'}</span>
                <span className="pending-bar-amount">₹{owedAmount.toFixed(2)}</span>
            </div>

            <div className="chat-messages" ref={chatBodyRef}>
                {/* Sentinel: sits at top — IntersectionObserver triggers auto-load when visible */}
                {hasMore && (
                    <div ref={sentinelRef} style={{ textAlign: 'center', padding: '8px 0', minHeight: 32 }}>
                        {loadingOlder && (
                            <span style={{
                                display: 'inline-flex', alignItems: 'center', gap: 6,
                                fontSize: 12, color: '#667eea', fontWeight: 600,
                            }}>
                                <span style={{
                                    width: 10, height: 10, border: '2px solid #667eea',
                                    borderTopColor: 'transparent', borderRadius: '50%',
                                    display: 'inline-block', animation: 'spin 0.6s linear infinite'
                                }} />
                                Loading older…
                            </span>
                        )}
                    </div>
                )}
                {loading && <div className="chat-loading">Loading…</div>}
                {!loading && messages.length === 0 && <div className="chat-empty">No messages yet.</div>}
                {messagesWithSeparators.map((msg) => {
                    if (msg.type === '__date__') {
                        return (
                            <div key={msg.id} className="date-separator">
                                <span>{msg.label}</span>
                            </div>
                        );
                    }

                    const isMe = msg.senderUid === user.uid;
                    const latestPending = [...messages].reverse().find((m) => m.type === 'pendingPayment' && !m.disputed);
                    const isLatestPending = msg.id === latestPending?.id;
                    const timeStr = formatTime(msg.createdAt);

                    return (
                        <div key={msg.id} className={`msg-row ${isMe ? 'me' : 'them'}`}>

                            {/* ── Split card: no delete in chat, becomes plain bubble after settled ── */}
                            {msg.type === 'split' && (
                                <div className="msg-with-time">
                                    <SplitCard
                                        msg={msg} isMe={isMe}
                                        settled={balance === 0}
                                        onEdit={isMe && balance !== 0 ? () => setEditSplit(msg) : null}
                                        onRequestDelete={!isMe ? () => { setDeleteReqTarget({ msg, type: 'split' }); setDeleteReqReason(''); } : null}
                                        timeStr={timeStr} tick={isMe ? <MsgTick status={getMsgStatus(msg)} /> : null}
                                        friends={friends} user={user} partner={friend}
                                    />
                                </div>
                            )}

                            {msg.type === 'paymentRequest' && (
                                <div className="msg-with-time">
                                    <DeleteMenu
                                        onDeleteForMe={() => onDeleteMessage(msg.id, 'me')}
                                        canDeleteForAll={false}
                                        canDeleteForMe={false}
                                        label="Payment request"
                                    >
                                        <PaymentRequestCard msg={msg} isMe={isMe}
                                            timeStr={timeStr} tick={isMe ? <MsgTick status={getMsgStatus(msg)} /> : null} />
                                    </DeleteMenu>
                                </div>
                            )}

                            {msg.type === 'moneyRequest' && (
                                <div className="msg-with-time">
                                    {isMe ? (
                                        <DeleteMenu
                                            onDeleteForMe={() => onDeleteMoneyRequest(msg, 'me')}
                                            onDeleteForAll={() => onDeleteMoneyRequest(msg, 'all')}
                                            canDeleteForAll={true}
                                            canDeleteForMe={false}
                                            label={msg.amount ? `₹${Number(msg.amount).toFixed(2)} request` : 'Money request'}
                                        >
                                            <MoneyRequestCard msg={msg} isMe={isMe}
                                                onPayNow={() => handlePay(Number(msg.amount))}
                                                payDisabled={payDisabled || hasPendingPayment}
                                                timeStr={timeStr} tick={isMe ? <MsgTick status={getMsgStatus(msg)} /> : null} />
                                        </DeleteMenu>
                                    ) : (
                                        <MoneyRequestCard msg={msg} isMe={isMe}
                                            onRequestDelete={() => { setDeleteReqTarget({ msg, type: 'moneyRequest' }); setDeleteReqReason(''); }}
                                            timeStr={timeStr} tick={null} />
                                    )}
                                </div>
                            )}

                            {msg.type === 'pendingPayment' && (
                                <div className="msg-with-time">
                                    {msg.disputed
                                        ? (() => {
                                            const iAmPayer = user.uid === msg.senderUid;
                                            const amt = <span className="pm-amount-inline">₹{Number(msg.amount).toFixed(2)}</span>;
                                            return iAmPayer
                                                ? <div className="payment-msg disputed">
                                                    <span className="pm-icon">⚠️</span>
                                                    <span className="pm-text">{friend.name} did not receive {amt} — please check your payment app</span>
                                                    <span className="pm-time">{timeStr}{isMe && <MsgTick status={getMsgStatus(msg)} />}</span>
                                                </div>
                                                : <div className="payment-msg disputed">
                                                    <span className="pm-icon">⚠️</span>
                                                    <span className="pm-text">You reported: you did not receive {amt}</span>
                                                    <span className="pm-time">{timeStr}</span>
                                                </div>;
                                        })()
                                        : isMe
                                            ? <PendingPaymentCard msg={msg} isMe={true} showActions={false}
                                                timeStr={timeStr} tick={<MsgTick status={getMsgStatus(msg)} />} />
                                            : <PendingPaymentCard msg={msg} isMe={false}
                                                showActions={isLatestPending}
                                                onConfirm={() => onPaymentDone(friend, msg.amount, msg.id)}
                                                onDispute={() => onPaymentDispute(friend, msg.amount, msg.id)}
                                                processing={processing}
                                                timeStr={timeStr} tick={null} />
                                    }
                                </div>
                            )}

                            {msg.type === 'payment' && (
                                <div className="msg-with-time">
                                    <DeleteMenu
                                        onDeleteForMe={() => onDeleteMessage(msg.id, 'me')}
                                        canDeleteForAll={false}
                                    >
                                        {(() => {
                                            const iAmPayer = user.uid === msg.senderUid;
                                            const payerName = msg.senderName || friend.name;
                                            const receiverName = msg.confirmedByName || friend.name;
                                            const amt = <span className="pm-amount-inline">₹{Number(msg.amount).toFixed(2)}</span>;
                                            const isCash = msg.method === 'cash';
                                            const foot = <span className="pm-time">{timeStr}{isMe && <MsgTick status={getMsgStatus(msg)} />}</span>;
                                            if (isCash) {
                                                return iAmPayer
                                                    ? <div className="payment-msg cash-settle"><span className="pm-icon">💵</span><span className="pm-text">You paid {receiverName} {amt} in cash</span>{foot}</div>
                                                    : <div className="payment-msg cash-settle"><span className="pm-icon">💵</span><span className="pm-text">{payerName} paid you {amt} in cash</span>{foot}</div>;
                                            }
                                            return iAmPayer
                                                ? <div className="payment-msg"><span className="pm-icon">✅</span><span className="pm-text">You paid to {receiverName} {amt}</span>{foot}</div>
                                                : <div className="payment-msg"><span className="pm-icon">✅</span><span className="pm-text">{payerName} paid to you {amt}</span>{foot}</div>;
                                        })()}
                                    </DeleteMenu>
                                </div>
                            )}

                            {msg.type === 'paymentDisputed' && (
                                <div className="msg-with-time">
                                    <DeleteMenu
                                        onDeleteForMe={() => onDeleteMessage(msg.id, 'me')}
                                        canDeleteForAll={false}
                                    >
                                        <div className="payment-msg disputed">
                                            ❌ {msg.text}
                                            <span className="pm-time">{timeStr}{isMe && <MsgTick status={getMsgStatus(msg)} />}</span>
                                        </div>
                                    </DeleteMenu>
                                </div>
                            )}

                            {msg.type === 'text' && (
                                <DeleteMenu
                                    onDeleteForMe={() => onDeleteMessage(msg.id, 'me')}
                                    onDeleteForAll={() => onDeleteMessage(msg.id, 'all')}
                                    canDeleteForAll={isMe}
                                >
                                    <div className="bubble">
                                        {msg.text}
                                        {timeStr && (
                                            <span className="bubble-time">
                                                {timeStr}{isMe && <MsgTick status={getMsgStatus(msg)} />}
                                            </span>
                                        )}
                                    </div>
                                </DeleteMenu>
                            )}

                            {/* Delete request card — shown to the creator (isMe = creator receiving the request) */}
                            {msg.type === 'deleteRequest' && (
                                <div className="msg-with-time">
                                    <div className="delete-req-card">
                                        <div className="dr-header">
                                            <span className="dr-icon">🗑️</span>
                                            <span className="dr-title">Delete Request</span>
                                        </div>
                                        <div className="dr-label">"{msg.targetLabel}"</div>
                                        <div className="dr-reason-label">Reason:</div>
                                        <div className="dr-reason">"{msg.reason}"</div>
                                        <div className="dr-from">— {msg.senderName}</div>
                                        {/* Only the creator (not the requester) sees the action buttons */}
                                        {!isMe && (
                                            <div className="dr-actions">
                                                <button className="dr-btn dr-decline" onClick={() => handleDeclineDeleteRequest(msg)}>✕ Decline</button>
                                                <button className="dr-btn dr-approve" onClick={() => handleApproveDeleteRequest(msg)}>✓ Delete</button>
                                            </div>
                                        )}
                                        <div className="card-time-row">{timeStr}{isMe && <MsgTick status={getMsgStatus(msg)} />}</div>
                                    </div>
                                </div>
                            )}

                            {msg.type === 'deleteRequestDeclined' && (
                                <div className="msg-with-time">
                                    <DeleteMenu
                                        onDeleteForMe={() => onDeleteMessage(msg.id, 'me')}
                                        canDeleteForAll={false}
                                    >
                                        <div className={`payment-msg ${msg.approved ? '' : 'disputed'}`}>
                                            <span className="pm-icon">{msg.approved ? '✅' : '❌'}</span>
                                            <span className="pm-text">{msg.text}</span>
                                            <span className="pm-time">{timeStr}{isMe && <MsgTick status={getMsgStatus(msg)} />}</span>
                                        </div>
                                    </DeleteMenu>
                                </div>
                            )}

                        </div>
                    );
                })}
                <div ref={bottomRef} />
            </div>

            {showPartialInput && iOwe && !hasPendingPayment && (
                <div className="modal-overlay" onClick={(e) => { if (e.target === e.currentTarget) setShowPartialInput(false); }}>
                    <div className="confirm-modal chat-center-modal">
                        <div className="confirm-icon">✂️</div>
                        <div className="confirm-title">Partial Payment</div>
                        <div className="confirm-sub">Max ₹{owedAmount.toFixed(2)}</div>
                        <input className="cash-input" type="number" placeholder="Enter amount ₹"
                            value={partialAmount} onChange={(e) => setPartialAmount(e.target.value)} min="0.01"
                            autoFocus />
                        <div className="confirm-actions">
                            <button className="confirm-no" onClick={() => setShowPartialInput(false)}>Cancel</button>
                            <button className="confirm-yes" onClick={handlePartialPay} disabled={payDisabled}>💳 Pay</button>
                        </div>
                    </div>
                </div>
            )}

            {/* Payment App Picker Modal */}
            {showAppPicker && (
                <div className="modal-overlay" style={{ zIndex: 99999 }} onMouseDown={() => setShowAppPicker(false)}>
                    <div className="modal-box app-picker-modal" onMouseDown={(e) => e.stopPropagation()}>
                        <h3 className="app-picker-title">Pay with</h3>

                        <div className="app-picker-grid">
                            {installedApps.map(app => {
                                const meta = UPI_APP_META[app.package] || { iconUrl: 'data:image/svg+xml;utf8,<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100"><rect width="100" height="100" fill="%23667eea" rx="20"/><path fill="white" d="M30 40h40v20H30z"/></svg>', label: app.name };
                                return (
                                    <div key={app.package} className="app-picker-item" onClick={() => onAppPickerSelect(app.package)}>
                                        <img src={meta.iconUrl} alt={meta.label} className="app-picker-icon" />
                                        <span className="app-picker-label">{meta.label}</span>
                                    </div>
                                );
                            })}
                        </div>

                        <div className="app-picker-footer" style={{ marginTop: 10 }}>
                            <button className="app-picker-more-btn" onClick={() => { setShowAppPicker(false); setShowManualPay(true); }}>
                                More Options (UPI ID)
                            </button>
                        </div>
                    </div>
                </div>
            )}

            {/* Manual Payment Fallback */}
            {showManualPay && (
                <div className="modal-overlay" style={{ zIndex: 99999 }} onMouseDown={(e) => { if (e.target === e.currentTarget) setShowManualPay(false); }}>
                    <div className="confirm-modal chat-center-modal manual-pay-modal" onMouseDown={(e) => e.stopPropagation()}>
                        <div className="confirm-icon" style={{ marginBottom: 4 }}>💸</div>
                        <div className="confirm-title" style={{ fontSize: 18 }}>Pay Manually</div>
                        <div className="manual-pay-info">
                            Pay to this UPI ID using any app yourself, then come back here and confirm.
                        </div>

                        <div className="upi-copy-box">
                            <span className="upi-copy-text" style={{ userSelect: 'all' }}>{friend.upi || friend.upiIds?.find((u) => u.active)?.id || ''}</span>
                            <button className="upi-copy-btn" onClick={() => {
                                navigator.clipboard.writeText(friend.upi || friend.upiIds?.find((u) => u.active)?.id || '');
                                showToast('UPI ID Copied!');
                            }}>📄 Copy</button>
                        </div>

                        <div className="confirm-actions" style={{ marginTop: 24, width: '100%' }}>
                            <button className="confirm-no" onClick={() => setShowManualPay(false)}>Cancel</button>
                            <button className="confirm-yes" onClick={handleManualConfirm} disabled={payDisabled}>OK</button>
                        </div>
                    </div>
                </div>
            )}

            {showCashModal && (
                <div className="modal-overlay">
                    <div className="confirm-modal">
                        <div className="confirm-icon">💵</div>
                        <div className="confirm-title">Cash Settlement</div>
                        <div className="confirm-sub">
                            How much did {friend.name} pay you in cash?
                            <div className="cash-pending-hint">Pending: ₹{owedAmount.toFixed(2)}</div>
                        </div>
                        <input className="cash-input" type="number" placeholder={`Max ₹${owedAmount.toFixed(2)}`}
                            value={cashAmount} onChange={(e) => setCashAmount(e.target.value)} min="0.01" />
                        <div className="confirm-actions">
                            <button className="confirm-yes" onClick={handleCashSettle} disabled={processing}
                                style={processing ? { opacity: 0.7, cursor: 'not-allowed' } : {}}>
                                {processing
                                    ? <span style={{ display: 'flex', alignItems: 'center', gap: 6 }}>
                                        <span style={{ width: 13, height: 13, border: '2px solid rgba(255,255,255,0.4)', borderTopColor: 'white', borderRadius: '50%', display: 'inline-block', animation: 'spin 0.6s linear infinite' }} />
                                        Settling…
                                    </span>
                                    : 'Settle'
                                }
                            </button>
                            <button className="confirm-no" onClick={() => setShowCashModal(false)} disabled={processing}>Cancel</button>
                        </div>
                    </div>
                </div>
            )}

            {showRequestInput && (
                <div className="modal-overlay" onClick={(e) => { if (e.target === e.currentTarget) setShowRequestInput(false); }}>
                    <div className="confirm-modal chat-center-modal">
                        <div className="confirm-icon">₹</div>
                        <div className="confirm-title">Request Money</div>
                        <div className="confirm-sub">from {friend.name}</div>
                        <input className="cash-input" type="number" placeholder="Amount ₹"
                            value={requestAmount} onChange={(e) => setRequestAmount(e.target.value)} min="0.01"
                            autoFocus />
                        <input className="cash-input" type="text" placeholder="Note (e.g. for dinner, rent…)"
                            value={requestNote} onChange={(e) => setRequestNote(e.target.value)}
                            style={{ marginTop: -8 }} />
                        <div className="confirm-actions">
                            <button className="confirm-no" onClick={() => setShowRequestInput(false)}>Cancel</button>
                            <button className="confirm-yes" onClick={handleRequest}>₹ Request</button>
                        </div>
                    </div>
                </div>
            )}

            {/* ── 5-button action bar ── */}
            {/* ── WhatsApp-style input bar ── */}
            <div className="chat-input-bar">
                {/* Action icons row */}
                <div className="cab-icons-row">
                    {/* Pay OR Remind — same slot, mutually exclusive */}
                    {iOwe ? (
                        <button
                            className={`cab-icon-btn${hasPendingPayment || payDisabled ? ' cab-icon-disabled' : ' cab-icon-pay'}`}
                            onClick={() => !hasPendingPayment && !payDisabled && handlePay(owedAmount)}
                            disabled={hasPendingPayment || payDisabled}
                            title={hasPendingPayment ? 'Waiting for confirmation' : `Pay ₹${owedAmount.toFixed(2)}`}
                        >
                            <span className="cib-icon">💸</span>
                            <span className="cib-label">{hasPendingPayment ? 'Waiting…' : `Pay ₹${owedAmount.toFixed(2)}`}</span>
                        </button>
                    ) : (
                        <button
                            className={`cab-icon-btn${!friendOwes || !canSendReminder().ok ? ' cab-icon-disabled' : ' cab-icon-remind'}`}
                            onClick={() => {
                                if (!friendOwes) return;
                                const check = canSendReminder();
                                if (!check.ok) { showToast(check.reason); return; }
                                handleRemind();
                            }}
                        >
                            <span className="cib-icon">🔔</span>
                            <span className="cib-label">
                                {!friendOwes ? 'Remind' : (() => {
                                    const check = canSendReminder();
                                    if (!check.ok && check.reason?.includes('min')) {
                                        const m = check.reason.match(/~(\d+) min/);
                                        return m ? `${m[1]}m cooldown` : 'Cooldown';
                                    }
                                    return 'Remind';
                                })()}
                            </span>
                        </button>
                    )}

                    <button
                        className={`cab-icon-btn${showRequestInput ? ' cab-icon-active' : ''}`}
                        onClick={() => { setShowRequestInput(v => !v); setShowPartialInput(false); }}
                    >
                        <span className="cib-icon cib-rupee">₹</span>
                        <span className="cib-label">Request</span>
                    </button>

                    <button
                        className={`cab-icon-btn${(!iOwe || hasPendingPayment) ? ' cab-icon-disabled' : showPartialInput ? ' cab-icon-active' : ''}`}
                        onClick={() => { if (!iOwe || hasPendingPayment) return; setShowPartialInput(v => !v); setShowRequestInput(false); }}
                        disabled={!iOwe || hasPendingPayment}
                        title={!iOwe ? 'Nothing to pay' : 'Pay a partial amount'}
                    >
                        <span className="cib-icon">
                            <svg width="22" height="14" viewBox="0 0 22 14" fill="none">
                                {/* note body */}
                                <rect x="0.5" y="0.5" width="13" height="13" rx="2" fill="#e8f5e9" stroke="#27ae60" strokeWidth="1.2" />
                                {/* inner border */}
                                <rect x="2" y="2" width="10" height="10" rx="1" fill="none" stroke="#27ae60" strokeWidth="0.5" strokeDasharray="1.5 1" />
                                {/* ₹ symbol */}
                                <text x="7" y="9.5" textAnchor="middle" fontSize="6" fontWeight="bold" fill="#27ae60">₹</text>
                                {/* corner dots */}
                                <circle cx="3" cy="3" r="0.8" fill="#27ae60" />
                                <circle cx="11" cy="3" r="0.8" fill="#27ae60" />
                                <circle cx="3" cy="11" r="0.8" fill="#27ae60" />
                                <circle cx="11" cy="11" r="0.8" fill="#27ae60" />
                                {/* torn right edge */}
                                <path d="M13.5 0.5 L15 2 L13.5 3.5 L15 5 L13.5 6.5 L15 8 L13.5 9.5 L15 11 L13.5 12.5" stroke="#27ae60" strokeWidth="1.1" strokeLinecap="round" strokeLinejoin="round" fill="none" />
                                {/* faded right half ghost */}
                                <rect x="15" y="0.5" width="6" height="13" rx="2" fill="#f0f0f0" stroke="#ccc" strokeWidth="0.8" opacity="0.5" />
                                <text x="18" y="9.5" textAnchor="middle" fontSize="6" fontWeight="bold" fill="#ccc" opacity="0.5">₹</text>
                            </svg>
                        </span>
                        <span className="cib-label">Partial Pay</span>
                    </button>
                </div>

                {/* Typing row */}
                <div className="chat-typing-row">
                    <input
                        ref={msgInputRef}
                        className="chat-type-input"
                        type="text"
                        placeholder="Message…"
                        value={text}
                        onChange={(e) => setText(e.target.value)}
                        onKeyDown={(e) => e.key === 'Enter' && handleSend()}
                    />
                    <button
                        className={`chat-send-btn${!text.trim() ? ' chat-send-disabled' : ''}`}
                        onClick={handleSend}
                        disabled={!text.trim()}
                    >
                        <svg width="18" height="18" viewBox="0 0 24 24" fill="none">
                            <path d="M22 2L11 13" stroke="white" strokeWidth="2.5" strokeLinecap="round" strokeLinejoin="round" />
                            <path d="M22 2L15 22L11 13L2 9L22 2Z" stroke="white" strokeWidth="2.5" strokeLinecap="round" strokeLinejoin="round" />
                        </svg>
                    </button>
                </div>
            </div>

            {editSplit && (
                <SplitModal
                    friends={friends}
                    initialData={editSplit}
                    onSplit={async (newData) => { await onEditSplit(editSplit, newData); setEditSplit(null); }}
                    onClose={() => setEditSplit(null)}
                    isEdit
                />
            )}

            {showCashModal && (
                <div className="modal-overlay">
                    <div className="confirm-modal">
                        <div className="confirm-icon">💵</div>
                        <div className="confirm-title">Cash Settlement</div>
                        <div className="confirm-sub">
                            How much did {friend.name} pay you in cash?
                            <div className="cash-pending-hint">Pending: ₹{owedAmount.toFixed(2)}</div>
                        </div>
                        <input className="cash-input" type="number" placeholder={`Max ₹${owedAmount.toFixed(2)}`}
                            value={cashAmount} onChange={(e) => setCashAmount(e.target.value)} min="0.01" />
                        <div className="confirm-actions">
                            <button className="confirm-yes" onClick={handleCashSettle} disabled={processing}
                                style={processing ? { opacity: 0.7, cursor: 'not-allowed' } : {}}>
                                {processing
                                    ? <span style={{ display: 'flex', alignItems: 'center', gap: 6 }}>
                                        <span style={{ width: 13, height: 13, border: '2px solid rgba(255,255,255,0.4)', borderTopColor: 'white', borderRadius: '50%', display: 'inline-block', animation: 'spin 0.6s linear infinite' }} />
                                        Settling…
                                    </span>
                                    : 'Settle'
                                }
                            </button>
                            <button className="confirm-no" onClick={() => setShowCashModal(false)} disabled={processing}>Cancel</button>
                        </div>
                    </div>
                </div>
            )}

            {deleteConfirm && (
                <div className="modal-overlay">
                    <div className="confirm-modal">
                        <div className="confirm-icon">⚠️</div>
                        <div className="confirm-title">Delete this split?</div>
                        <div className="confirm-sub">
                            {balance === 0
                                ? `This split was already settled. Deleting it means ${friend.name} will owe you ₹${Number(deleteConfirm.msg.friendShare || deleteConfirm.msg.myShare || 0).toFixed(2)} again.`
                                : `This will cancel the ₹${Number(deleteConfirm.msg.friendShare || deleteConfirm.msg.myShare || 0).toFixed(2)} debt.`
                            }
                        </div>
                        <div className="confirm-actions">
                            <button className="confirm-no" onClick={() => setDeleteConfirm(null)}>Cancel</button>
                            <button className="confirm-yes" style={{ background: 'linear-gradient(135deg,#f5576c,#f093fb)' }}
                                onClick={() => { onDeleteSplit(deleteConfirm.msg); setDeleteConfirm(null); }}>
                                Delete
                            </button>
                        </div>
                    </div>
                </div>
            )}

            {/* Delete request reason modal */}
            {deleteReqTarget && (
                <div className="modal-overlay" onClick={(e) => { if (e.target === e.currentTarget) { setDeleteReqTarget(null); setDeleteReqReason(''); } }}>
                    <div className="confirm-modal chat-center-modal">
                        <div className="confirm-icon">🗑️</div>
                        <div className="confirm-title">Request Delete</div>
                        <div className="confirm-sub">
                            "{deleteReqTarget.msg.splitName || `₹${Number(deleteReqTarget.msg.amount || 0).toFixed(2)} request`}"
                        </div>
                        <input
                            className="cash-input"
                            type="text"
                            placeholder="Reason for deletion…"
                            value={deleteReqReason}
                            onChange={(e) => setDeleteReqReason(e.target.value)}
                            autoFocus
                        />
                        <div className="confirm-actions">
                            <button className="confirm-no" onClick={() => { setDeleteReqTarget(null); setDeleteReqReason(''); }}>Cancel</button>
                            <button className="confirm-yes" onClick={handleSendDeleteRequest} disabled={!deleteReqReason.trim()}>Send Request</button>
                        </div>
                    </div>
                </div>
            )}

            {toast && <div className="chat-toast">{toast}</div>}
        </div>
    );
};

const ParticipantAvatars = ({ names = [], friends = [], user, size = 24, isMe = true, partner = null }) => {
    // 'You' in allParticipants always refers to the CREATOR of the split.
    // When the creator views (isMe): 'You' = current user's photo.
    // When the receiver views (!isMe): 'You' = the sender/partner's photo.
    const all = names.map((name) => {
        if (name === 'You') {
            return isMe
                ? { name: 'You', photo: user?.photo }
                : { name: partner?.name || 'Them', photo: partner?.photo || null };
        }
        // The current viewer's own name (not 'You') → their own photo
        if (name === user?.name) return { name: 'You', photo: user?.photo };
        // Someone else → look up in friends list by name
        const match = friends.find((f) => f.name === name);
        return { name, photo: match?.photo || null };
    });

    const colors = ['#667eea', '#764ba2', '#a78bfa', '#43e97b', '#f5576c'];
    return (
        <div className="split-avatars">
            {all.slice(0, 5).map((p, i) => {
                const initial = p.name?.charAt(0)?.toUpperCase() || '?';
                return p.photo
                    ? <img key={i} src={p.photo} alt={p.name} referrerPolicy="no-referrer"
                        style={{
                            width: size, height: size, borderRadius: '50%', objectFit: 'cover',
                            border: '2px solid white', marginLeft: i > 0 ? -8 : 0, zIndex: all.length - i
                        }} />
                    : <div key={i} style={{
                        width: size, height: size, borderRadius: '50%',
                        background: colors[i % colors.length], color: 'white',
                        display: 'flex', alignItems: 'center', justifyContent: 'center',
                        fontSize: size * 0.42, fontWeight: 700, flexShrink: 0,
                        border: '2px solid white', marginLeft: i > 0 ? -8 : 0, zIndex: all.length - i
                    }}>
                        {initial}
                    </div>;
            })}
            {all.length > 5 && (
                <div style={{
                    width: size, height: size, borderRadius: '50%', background: '#e8ecff',
                    color: '#667eea', display: 'flex', alignItems: 'center', justifyContent: 'center',
                    fontSize: 9, fontWeight: 700, border: '2px solid white', marginLeft: -8
                }}>
                    +{all.length - 5}
                </div>
            )}
        </div>
    );
};

const SplitCard = ({ msg, isMe, onEdit, onRequestDelete, settled, timeStr, tick, friends = [], user, partner = null }) => {
    const [showActions, setShowActions] = useState(false);
    const lp = useLongPress(() => setShowActions(true));

    useEffect(() => {
        if (!showActions) return;
        const dismiss = () => setShowActions(false);
        document.addEventListener('touchstart', dismiss, { once: true });
        document.addEventListener('mousedown', dismiss, { once: true });
        return () => {
            document.removeEventListener('touchstart', dismiss);
            document.removeEventListener('mousedown', dismiss);
        };
    }, [showActions]);

    return (
        <div className={`split-card${settled ? ' split-card-settled' : ''}`} {...lp}>
            <div className="split-card-header">
                <span>🧾</span>
                <span style={{ display: 'flex', flexDirection: 'column', gap: 2 }}>
                    <span>{isMe ? 'You' : msg.senderName} created a split</span>
                    {msg.splitName && <span className="split-name-highlight">{msg.splitName}</span>}
                </span>
                {settled && <span className="split-settled-badge">✓ Settled</span>}
                {showActions && isMe && onEdit && !settled && (
                    <div className="split-actions" onMouseDown={(e) => e.stopPropagation()} onTouchStart={(e) => e.stopPropagation()}>
                        <button className="split-action-btn" onClick={() => { onEdit(); setShowActions(false); }}>✏️</button>
                    </div>
                )}
            </div>
            {msg.allParticipants?.length > 0 && (
                <div className="split-participants-row">
                    <ParticipantAvatars names={msg.allParticipants} friends={friends} user={user} isMe={isMe} partner={partner} />
                    <span className="split-participants-names">{msg.allParticipants.join(', ')}</span>
                </div>
            )}
            {msg.items?.length > 0 && (
                <ul className="split-items">
                    {msg.items.map((item, i) => (
                        <li key={i}><span>{item.name}</span><span>₹{Number(item.price).toFixed(2)}</span></li>
                    ))}
                </ul>
            )}
            <div className="split-row"><span>Total</span><span>₹{Number(msg.total).toFixed(2)}</span></div>
            <div className="split-row my-share"><span>Your share</span><span>₹{Number(msg.myShare).toFixed(2)}</span></div>
            {msg.note && <div className="split-note">💬 {msg.note}</div>}
            {showActions && !isMe && onRequestDelete && (
                <button
                    className="split-req-delete-btn"
                    onMouseDown={(e) => e.stopPropagation()}
                    onTouchStart={(e) => e.stopPropagation()}
                    onClick={() => { setShowActions(false); onRequestDelete(); }}
                >🗑 Request Delete</button>
            )}
            {timeStr && <div className="card-time-row">{timeStr}{tick}</div>}
        </div>
    );
};

const PendingPaymentCard = ({ msg, isMe, showActions, onConfirm, onDispute, timeStr, tick, processing = false }) => {
    const busy = useRef(false);
    const guard = (fn) => async () => {
        if (busy.current || processing) return;
        busy.current = true;
        try { await fn(); } finally { busy.current = false; }
    };
    return (
    <div className="pending-payment-card">
        <div className="pending-header">
            <span style={{ fontSize: 24 }}>⏳</span>
            <div>
                <div className="pending-amount">₹{Number(msg.amount).toFixed(2)}</div>
                <div className="pending-label">
                    {isMe ? `Waiting for ${msg.receiverName || 'receiver'} to confirm` : `${msg.senderName} sent you`}
                </div>
            </div>
        </div>
        {!isMe && showActions && (
            <div className="pending-actions">
                <button className="pending-btn received" onClick={guard(onConfirm)} disabled={processing}
                    style={processing ? { opacity: 0.7 } : {}}>
                    {processing ? '…' : '✓ Received'}
                </button>
                <button className="pending-btn not-received" onClick={guard(onDispute)} disabled={processing}
                    style={processing ? { opacity: 0.7 } : {}}>
                    {processing ? '…' : '✗ Not Received'}
                </button>
            </div>
        )}
        {timeStr && <div className="card-time-row">{timeStr}{tick}</div>}
    </div>
    );
};


const PaymentRequestCard = ({ msg, isMe, timeStr, tick }) => (
    <div className="payment-request-card">
        <div className="pr-top">
            <div className="pr-icon">💸</div>
            <div className="pr-body">
                <div className="pr-title">{isMe ? 'You requested' : `${msg.senderName} requested`} payment</div>
                <div className="pr-amount">₹{Number(msg.amount).toFixed(2)}</div>
            </div>
        </div>
        {timeStr && <div className="card-time-row">{timeStr}{tick}</div>}
    </div>
);

const MoneyRequestCard = ({ msg, isMe, onRequestDelete, timeStr, tick }) => {
    const [showActions, setShowActions] = useState(false);
    const lp = useLongPress(() => setShowActions(true));

    useEffect(() => {
        if (!showActions) return;
        const dismiss = () => setShowActions(false);
        document.addEventListener('touchstart', dismiss, { once: true });
        document.addEventListener('mousedown', dismiss, { once: true });
        return () => {
            document.removeEventListener('touchstart', dismiss);
            document.removeEventListener('mousedown', dismiss);
        };
    }, [showActions]);

    return (
        <div className="money-request-card" {...lp}>
            <div className="mr-top">
                <span className="mr-icon">₹</span>
                <div className="mr-badge">{isMe ? 'You requested' : 'Requesting'}</div>
            </div>
            <div className="mr-amount">₹{Number(msg.amount).toFixed(2)}</div>
            {msg.note ? <div className="mr-note">"{msg.note}"</div> : null}
            <div className="mr-from">
                {isMe ? `from ${msg.receiverName}` : `${msg.senderName} is asking you`}
            </div>
            {showActions && !isMe && onRequestDelete && (
                <button
                    className="split-req-delete-btn"
                    onMouseDown={(e) => e.stopPropagation()}
                    onTouchStart={(e) => e.stopPropagation()}
                    onClick={() => { setShowActions(false); onRequestDelete(); }}
                >🗑 Request Delete</button>
            )}
            {timeStr && <div className="card-time-row">{timeStr}{tick}</div>}
        </div>
    );
};

export default Chat;
