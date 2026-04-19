import React, { useState, useRef, useEffect } from 'react';
import './Home.css';
import EditProfile from '../EditProfile/EditProfile';

const avatarColor = (name) => {
    const colors = ['#667eea', '#f093fb', '#f5576c', '#4facfe', '#43e97b', '#fa709a', '#a18cd1', '#fda085'];
    return colors[(name?.charCodeAt(0) || 0) % colors.length];
};

const UserAvatar = ({ name, photo, email, size = 46, onClick, className }) => {
    const [imgErr, setImgErr] = useState(false);
    const initial = name?.charAt(0)?.toUpperCase() || '?';
    // Use Google photo only — no gravatar network call
    const src = photo && photo !== '' && !imgErr ? photo : null;
    if (src) {
        return <img src={src} alt={name} className={className || 'header-photo'}
            style={{ width: size, height: size, borderRadius: '50%', objectFit: 'cover' }}
            onClick={onClick}
            referrerPolicy="no-referrer"
            onError={() => setImgErr(true)} />;
    }
    return (
        <div onClick={onClick} style={{
            width: size, height: size, borderRadius: '50%', background: avatarColor(name), color: 'white',
            display: 'flex', alignItems: 'center', justifyContent: 'center',
            fontSize: size * 0.43, fontWeight: 700, cursor: onClick ? 'pointer' : 'default',
            border: '2.5px solid rgba(255,255,255,0.6)', flexShrink: 0,
        }}>{initial}</div>
    );
};

const FriendAvatar = ({ friend, size = 44 }) => (
    <UserAvatar name={friend.name} photo={friend.photo} email={friend.email} size={size} className="friend-photo" />
);

// Long-press hook
const useLongPress = (onLongPress) => {
    const timer = useRef(null);
    const fired = useRef(false);
    const start = (e) => {
        e.preventDefault();
        fired.current = false;
        timer.current = setTimeout(() => {
            fired.current = true;
            onLongPress();
        }, 600);
    };
    const cancel = () => {
        if (!fired.current) clearTimeout(timer.current);
    };
    // Swallow the click that fires right after long press
    const handleClick = (e) => {
        if (fired.current) {
            e.stopPropagation();
            e.preventDefault();
            fired.current = false;
        }
    };
    return { onMouseDown: start, onMouseUp: cancel, onMouseLeave: cancel, onTouchStart: start, onTouchEnd: cancel, onClickCapture: handleClick };
};

const FriendCard = ({ friend, balance, hasUnread, onFriendClick, onDeleteRequest, selectionMode, isSelected, onSelect }) => {
    const lp = useLongPress(() => onSelect(friend));

    const handleClick = () => {
        if (selectionMode) {
            onSelect(friend);
        } else {
            onFriendClick(friend);
        }
    };

    return (
        <div
            className={`friend-card${isSelected ? ' selected' : ''}${selectionMode ? ' selection-mode' : ''}`}
            {...lp}
            onClick={handleClick}
        >
            {/* Selection checkbox indicator */}
            {selectionMode && (
                <div className={`select-check ${isSelected ? 'checked' : ''}`}>
                    {isSelected && <span>✓</span>}
                </div>
            )}

            <div className="friend-avatar-wrap">
                <FriendAvatar friend={friend} />
                {hasUnread && !selectionMode && <span className="unread-dot" />}
            </div>
            <div className="friend-info">
                <div className="friend-name">{friend.name}</div>
                <div className="friend-sub">{friend.phone || friend.email || ''}</div>
            </div>
            <div className="friend-right">
                <div className={`friend-balance ${balance > 0.01 ? 'positive' : balance < -0.01 ? 'negative' : 'neutral'}`}>
                    {balance > 0.01 ? `+₹${balance.toFixed(2)}` : balance < -0.01 ? `-₹${Math.abs(balance).toFixed(2)}` : '✓'}
                </div>
                <div className="balance-sub">
                    {balance > 0.01 ? 'gets back' : balance < -0.01 ? 'to pay' : 'settled'}
                </div>
            </div>
        </div>
    );
};

const Home = ({
    user, friends, ledger, loading, friendsDataReady = false,
    onFriendClick, onAddFriendClick, onRemoveFriend,
    onSplitClick, onLogout, onUpdateProfile, unread = {}, lastMsg = {},
    friendRequests = [], onAcceptRequest, onDeclineRequest,
    onModalChange, processing = false,
}) => {
    const [showEdit, setShowEdit] = useState(false);
    const [showSettings, setShowSettings] = useState(false);
    const [darkMode, setDarkMode] = useState(() => localStorage.getItem('darkMode') === 'true');
    const [deleteConfirm, setDeleteConfirm] = useState(null);
    const [logoutConfirm, setLogoutConfirm] = useState(false);
    const [selectedFriends, setSelectedFriends] = useState([]);
    const [friendSearch, setFriendSearch] = useState('');
    const [showSearch, setShowSearch] = useState(false);
    const [refreshing, setRefreshing] = useState(false);
    const [refreshDone, setRefreshDone] = useState(false);

    const handleRefresh = async () => {
        if (refreshing) return;
        setRefreshing(true);
        try {
            const { disableNetwork, enableNetwork } = await import('firebase/firestore');
            const { db: firestoreDb } = await import('../../firebase');
            await disableNetwork(firestoreDb);
            await enableNetwork(firestoreDb);
        } catch (_) { }
        setRefreshing(false);
        setRefreshDone(true);
        setTimeout(() => setRefreshDone(false), 2000);
    };

    const selectionMode = selectedFriends.length > 0;

    useEffect(() => {
        document.body.classList.toggle('dark', darkMode);
        localStorage.setItem('darkMode', darkMode);
        // Update status bar / navigation bar color to match app mode
        const meta = document.querySelector('meta[name="theme-color"]');
        if (meta) meta.setAttribute('content', darkMode ? '#0f0f1a' : '#f7f8fc');
        // Notify Flutter WebView to update system UI colors immediately
        if (typeof window.Android !== 'undefined') {
            window.Android.postMessage('darkMode|' + darkMode);
        }
    }, [darkMode]);

    // Notify parent when any modal is open so back button closes it
    useEffect(() => {
        const isOpen = showEdit || showSettings;
        const closeFn = showEdit
            ? () => setShowEdit(false)
            : showSettings
                ? () => setShowSettings(false)
                : null;
        onModalChange?.(isOpen, closeFn);
    }, [showEdit, showSettings, onModalChange]);

    // Recommendation sort: unread first → most recently active
    // Only applied once friendsDataReady (lastMsg data loaded) to prevent flash
    const sortedFriends = [...(friends || [])].sort((a, b) => {
        const aUnread = (unread || {})[a?.uid] ? 1 : 0;
        const bUnread = (unread || {})[b?.uid] ? 1 : 0;
        if (bUnread !== aUnread) return bUnread - aUnread;
        return ((lastMsg || {})[b?.uid] || 0) - ((lastMsg || {})[a?.uid] || 0);
    }).filter(f => !friendSearch || f?.name?.toLowerCase().includes(friendSearch.toLowerCase()));

    const totalGet = Object.values(ledger || {}).filter(v => typeof v === 'number' && v > 0).reduce((a, b) => a + b, 0);
    const totalOwe = Object.values(ledger || {}).filter(v => typeof v === 'number' && v < 0).reduce((a, b) => a + b, 0);
    const activeUpi = (Array.isArray(user?.upiIds) ? user.upiIds.find(u => u?.active)?.id : null) || user?.upi || '';

    const toggleSelect = (friend) => {
        setSelectedFriends(prev => {
            const exists = prev.some(f => f.uid === friend.uid);
            return exists ? prev.filter(f => f.uid !== friend.uid) : [...prev, friend];
        });
    };

    const handleCreateSplit = () => {
        onSplitClick(selectedFriends);
        setSelectedFriends([]);
    };

    const handleDeleteSelected = () => {
        setDeleteConfirm(selectedFriends);
        setSelectedFriends([]);
    };

    // Dismiss selection on outside tap (not on a friend card)
    const handleContainerClick = (e) => {
        if (selectionMode && e.target?.classList?.contains?.('friend-list')) {
            setSelectedFriends([]);
        }
    };

    return (
        <div className="home-container">

            {/* ── Sticky top: header + UPI + summary + friends header ── */}
            <div className="home-top">
                <div className="home-header">
                    <div className="home-header-left">
                        <UserAvatar name={user.name} photo={user.photo} email={user.email} size={46} />
                        <div>
                            <div className="header-name">{user.name}</div>
                            {activeUpi && (
                                <div className="upi-pill">
                                    <span className="upi-pill-icon">💳</span>
                                    <span className="upi-pill-id">{activeUpi}</span>
                                </div>
                            )}
                        </div>
                    </div>
                    <div className="header-right">
                        <button className="settings-btn" onClick={() => setShowSettings(true)}>⚙️</button>
                    </div>
                </div>

                <div className="summary-bar">
                    <div className="summary-item">
                        <span className="summary-label">To Receive</span>
                        <span className="summary-amount positive">₹{totalGet.toFixed(2)}</span>
                    </div>
                    <div className="summary-divider" />
                    <div className="summary-item">
                        <span className="summary-label">To Pay</span>
                        <span className="summary-amount negative">₹{Math.abs(totalOwe).toFixed(2)}</span>
                    </div>
                </div>

                <div className="friends-section-header">
                    <div className="section-header">
                        <span className="section-title">
                            Friends
                            {selectionMode && <span className="selection-count"> · {selectedFriends.length} selected</span>}
                        </span>
                        {selectionMode ? (
                            <div style={{ display: 'flex', gap: 8, alignItems: 'center' }}>
                                <button className="add-friend-btn delete-sel-btn" onClick={handleDeleteSelected}>🗑 Delete</button>
                                <button className="cancel-icon-btn" onClick={() => setSelectedFriends([])} aria-label="Cancel selection">✕</button>
                            </div>
                        ) : (
                            <div style={{ display: 'flex', gap: 8, alignItems: 'center' }}>
                                <button className="search-icon-btn" onClick={() => { setShowSearch(v => !v); setFriendSearch(''); }} aria-label="Search friends">🔍</button>
                                <button className="add-friend-btn" onClick={onAddFriendClick}>+</button>
                            </div>
                        )}
                    </div>

                    {showSearch && !selectionMode && (
                        <div className="friend-search-wrap">
                            <span>🔍</span>
                            <input
                                className="friend-search-input"
                                type="text"
                                placeholder="Search friends…"
                                value={friendSearch}
                                onChange={(e) => setFriendSearch(e.target.value)}
                                autoFocus
                            />
                            {friendSearch && (
                                <button className="friend-search-clear" onClick={() => setFriendSearch('')}>✕</button>
                            )}
                        </div>
                    )}
                </div>
            </div>

            {/* ── Scrollable friends list only ── */}
            <div className="home-scroll" onClick={handleContainerClick}>
                {/* ── Friend Requests ── */}
                {friendRequests.length > 0 && (
                    <div className="friend-requests-section">
                        <div className="friend-requests-title">
                            Friend Requests <span className="friend-requests-badge">{friendRequests.length}</span>
                        </div>
                        {friendRequests.map(req => (
                            <div key={req.id} className="friend-request-card">
                                <div className="friend-request-avatar">
                                    {req.fromPhoto
                                        ? <img src={req.fromPhoto} alt={req.fromName} referrerPolicy="no-referrer"
                                            style={{ width: 44, height: 44, borderRadius: '50%', objectFit: 'cover' }} />
                                        : <div style={{
                                            width: 44, height: 44, borderRadius: '50%',
                                            background: '#667eea', color: 'white',
                                            display: 'flex', alignItems: 'center', justifyContent: 'center',
                                            fontWeight: 700, fontSize: 18,
                                        }}>{req.fromName?.charAt(0)?.toUpperCase()}</div>
                                    }
                                </div>
                                <div className="friend-request-info">
                                    <div className="friend-request-name">{req.fromName}</div>
                                    <div className="friend-request-phone">{req.fromPhone}</div>
                                </div>
                                <div className="friend-request-actions">
                                    <button className="freq-decline-btn" onClick={() => onDeclineRequest(req)}>✕</button>
                                    <button className="freq-accept-btn" onClick={() => onAcceptRequest(req)}>✓ Accept</button>
                                </div>
                            </div>
                        ))}
                    </div>
                )}
                <div className="friends-section">
                    {loading ? (
                        <div className="list-loading">{[1, 2, 3].map(i => <div key={i} className="skeleton-card" />)}</div>
                    ) : friends.length === 0 ? (
                        <div className="empty-state">
                            <div className="empty-icon">👥</div>
                            <p>No friends yet. Add someone to split expenses.</p>
                        </div>
                    ) : (
                        <div className="friend-list">
                            {/* Show skeleton cards until lastMsg data is ready (prevents sort order flash) */}
                            {!friendsDataReady
                                ? [1, 2, 3].map(i => <div key={i} className="skeleton-card" />)
                                : sortedFriends.map((friend) => {
                                    const balance = ledger[friend.uid] || 0;
                                    const hasUnread = unread[friend.uid];
                                    const isSelected = selectedFriends.some(f => f.uid === friend.uid);
                                    return (
                                        <FriendCard
                                            key={friend.uid}
                                            friend={friend}
                                            balance={balance}
                                            hasUnread={hasUnread}
                                            onFriendClick={onFriendClick}
                                            onDeleteRequest={(f) => setDeleteConfirm(f)}
                                            selectionMode={selectionMode}
                                            isSelected={isSelected}
                                            onSelect={toggleSelect}
                                        />
                                    );
                                })}
                        </div>
                    )}
                </div>
            </div>

            {/* ── Bottom split bar ── */}
            <div className="selection-bar">
                <button className="sel-split-btn" onClick={selectionMode ? handleCreateSplit : () => onSplitClick([])}>
                    {selectionMode && (
                        <div className="sel-split-avatars">
                            {selectedFriends.slice(0, 4).map((f, i) => (
                                <div key={f.uid} className="sel-split-avatar" style={{ zIndex: 10 - i, marginLeft: i > 0 ? -10 : 0 }}>
                                    <UserAvatar name={f.name} photo={f.photo} size={24} />
                                </div>
                            ))}
                            {selectedFriends.length > 4 && (
                                <div className="sel-split-avatar-more">+{selectedFriends.length - 4}</div>
                            )}
                        </div>
                    )}
                    <span className="sel-split-label">Create Split</span>
                </button>
            </div>

            {/* Logout confirm */}
            {logoutConfirm && (
                <div className="confirm-overlay">
                    <div className="confirm-dialog">
                        <div style={{ fontSize: 38, marginBottom: 10 }}>👋</div>
                        <div className="confirm-dialog-title">Log out?</div>
                        <div className="confirm-dialog-sub">You'll need to sign in again to access your account.</div>
                        <div className="confirm-dialog-actions">
                            <button className="confirm-dialog-no" onClick={() => setLogoutConfirm(false)}>Cancel</button>
                            <button className="confirm-dialog-yes" onClick={() => { setLogoutConfirm(false); onLogout(); }}>Log Out</button>
                        </div>
                    </div>
                </div>
            )}

            {/* Delete friend confirm */}
            {deleteConfirm && (() => {
                const list = Array.isArray(deleteConfirm) ? deleteConfirm : [deleteConfirm];
                const names = list.map(f => f.name).join(', ');
                const unsettled = list.filter(f => (ledger[f.uid] || 0) !== 0);
                const hasDebt = unsettled.length > 0;
                return (
                    <div className="confirm-overlay">
                        <div className="confirm-dialog">
                            <div style={{ fontSize: 38, marginBottom: 10 }}>{hasDebt ? '⚠️' : '👤'}</div>
                            <div className="confirm-dialog-title">
                                {hasDebt
                                    ? 'Settle Up First'
                                    : `Remove ${list.length > 1 ? `${list.length} friends` : names}?`
                                }
                            </div>
                            {hasDebt ? (
                                <div className="confirm-dialog-sub" style={{ color: '#e74c3c' }}>
                                    {unsettled.length > 1
                                        ? `${unsettled.length} friends have unsettled balances. Please settle all amounts before removing.`
                                        : (() => {
                                            const amt = ledger[unsettled[0].uid];
                                            return amt > 0
                                                ? `${unsettled[0].name} owes you ₹${Math.abs(amt).toFixed(2)}. Ask them to pay you before removing.`
                                                : `You owe ${unsettled[0].name} ₹${Math.abs(amt).toFixed(2)}. Pay them before removing.`;
                                        })()
                                    }
                                </div>
                            ) : (
                                <div className="confirm-dialog-sub">
                                    {list.length > 1
                                        ? `This will remove ${names} from your friends list.`
                                        : 'This will remove them from your friends list.'} Their splits will be hidden from your view only.
                                </div>
                            )}
                            <div className="confirm-dialog-actions">
                                <button className="confirm-dialog-no" onClick={() => setDeleteConfirm(null)}>
                                    {hasDebt ? 'OK' : 'Cancel'}
                                </button>
                                {!hasDebt && (
                                    <button
                                        className="confirm-dialog-yes danger"
                                        disabled={processing}
                                        onClick={() => { list.forEach(f => onRemoveFriend(f.uid)); setDeleteConfirm(null); }}
                                        style={processing ? { opacity: 0.7, cursor: 'not-allowed' } : {}}
                                    >
                                        {processing
                                            ? <span style={{ display: 'flex', alignItems: 'center', gap: 6 }}>
                                                <span style={{ width: 14, height: 14, border: '2px solid rgba(255,255,255,0.4)', borderTopColor: 'white', borderRadius: '50%', display: 'inline-block', animation: 'spin 0.6s linear infinite' }} />
                                                Removing…
                                            </span>
                                            : 'Remove'
                                        }
                                    </button>
                                )}
                            </div>
                        </div>
                    </div>
                );
            })()}

            {showEdit && (
                <EditProfile user={user} onSave={onUpdateProfile} onClose={() => setShowEdit(false)} />
            )}

            {/* Settings panel */}
            {showSettings && (
                <div className="settings-overlay" onClick={(e) => e.target === e.currentTarget && setShowSettings(false)}>
                    <div className="settings-box">
                        <div className="settings-header">
                            <span className="settings-title">Settings</span>
                            <button className="settings-close" onClick={() => setShowSettings(false)}>✕</button>
                        </div>

                        <div className="settings-profile-row">
                            <UserAvatar name={user.name} photo={user.photo} email={user.email} size={48} className="settings-avatar-img" />
                            <div className="settings-profile-info">
                                <div className="settings-profile-name">{user.name}</div>
                                <div className="settings-profile-email">{user.email}</div>
                            </div>
                        </div>

                        <div className="settings-divider" />

                        <button className="settings-row" onClick={handleRefresh} disabled={refreshing}>
                            <span className={`settings-row-icon${refreshing ? ' spin-icon' : ''}`} style={{ display: 'flex', alignItems: 'center' }}>
                                {refreshDone ? (
                                    <svg width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="#27ae60" strokeWidth="2.5" strokeLinecap="round" strokeLinejoin="round"><path d="M22 11.08V12a10 10 0 1 1-5.93-9.14"/><polyline points="22 4 12 14.01 9 11.01"/></svg>
                                ) : (
                                    <svg width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="#667eea" strokeWidth="2.5" strokeLinecap="round" strokeLinejoin="round">
                                        <path d="M21.5 2v6h-6M21.34 15.57a10 10 0 1 1-.92-10.44l5.58 5.58"/>
                                    </svg>
                                )}
                            </span>
                            <span className="settings-row-label" style={refreshDone ? { color: '#27ae60', fontWeight: 600 } : {}}>
                                {refreshDone ? 'Data Refreshed' : refreshing ? 'Refreshing...' : 'Refresh'}
                            </span>
                        </button>

                        <div className="settings-divider" />

                        <button className="settings-row" onClick={() => { setShowSettings(false); setShowEdit(true); }}>
                            <span className="settings-row-icon">✏️</span>
                            <span className="settings-row-label">Edit Profile & UPI</span>
                            <span className="settings-row-arrow">›</span>
                        </button>

                        <div className="settings-divider" />

                        <div className="settings-row">
                            <span className="settings-row-icon">{darkMode ? '🌙' : '☀️'}</span>
                            <span className="settings-row-label">{darkMode ? 'Dark Mode' : 'Light Mode'}</span>
                            <div className="settings-toggle" onClick={() => setDarkMode(v => !v)}>
                                <div className={`toggle-track ${darkMode ? 'on' : ''}`}>
                                    <div className="toggle-thumb" />
                                </div>
                            </div>
                        </div>

                        <div className="settings-divider" />

                        <button className="settings-row logout-row" onClick={() => { setShowSettings(false); setLogoutConfirm(true); }}>
                            <span className="settings-row-icon">🚪</span>
                            <span className="settings-row-label">Log Out</span>
                            <span className="settings-row-arrow">›</span>
                        </button>
                    </div>
                </div>
            )}
        </div>
    );
};

export default Home;
