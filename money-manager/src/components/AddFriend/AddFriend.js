import React, { useState, useCallback, useEffect } from 'react';
import './AddFriend.css';
import { searchUsersByPhone, searchUsersByName, sendFriendRequest, checkPendingRequest } from '../../hooks/useFirestore';

const avatarColor = (name) => {
  const colors = ['#667eea','#f093fb','#f5576c','#4facfe','#43e97b','#fa709a','#a18cd1','#fda085'];
  return colors[(name?.charCodeAt(0) || 0) % colors.length];
};

const SearchAvatar = ({ user }) => {
  const [imgErr, setImgErr] = useState(false);
  const src = user.photo && !imgErr ? user.photo : null;
  if (src) {
    return <img src={src} alt={user.name} className="af-avatar af-avatar-img"
      referrerPolicy="no-referrer"
      onError={() => setImgErr(true)} />;
  }
  return (
    <div className="af-avatar" style={{ background: avatarColor(user.name), color: '#fff', display: 'flex', alignItems: 'center', justifyContent: 'center', fontWeight: 700 }}>
      {user.name?.charAt(0)?.toUpperCase()}
    </div>
  );
};

// Per-user button that checks pending state on mount
const AddButton = ({ uid, myUid, myProfile, isFriend, onSent }) => {
  // 'idle' | 'sent' | 'received' | 'friend' | 'loading'
  const [state, setState] = useState(isFriend ? 'friend' : 'loading');

  useEffect(() => {
    if (isFriend) { setState('friend'); return; }
    checkPendingRequest(myUid, uid).then(res => {
      setState(res || 'idle');
    });
  }, [uid, myUid, isFriend]);

  const handleClick = async () => {
    if (state !== 'idle') return;
    setState('loading');
    await sendFriendRequest(myUid, myProfile, uid);
    setState('sent');
    onSent?.();
  };

  if (state === 'friend')   return <span className="af-status-tag af-tag-friend">Friends</span>;
  if (state === 'sent')     return <span className="af-status-tag af-tag-sent">Requested</span>;
  if (state === 'received') return <span className="af-status-tag af-tag-received">Respond ↓</span>;
  if (state === 'loading')  return <span className="af-status-tag">…</span>;
  return (
    <button className="af-add-icon-btn" onClick={handleClick} aria-label="Send friend request">
      + Add
    </button>
  );
};

const AddFriend = ({ myUid, myProfile, existingFriends, onBack, preloadedSuggestions = [], preloadedLoading = false }) => {
  const [searchTerm, setSearchTerm] = useState('');
  const [results, setResults] = useState([]);
  const [searching, setSearching] = useState(false);
  const [searchError, setSearchError] = useState('');

  const handleSearch = async () => {
    if (!searchTerm.trim()) return;
    setSearching(true);
    setSearchError('');
    try {
      let found = [];
      if (/^\d+$/.test(searchTerm.trim())) {
        found = await searchUsersByPhone(searchTerm.trim());
      } else {
        found = await searchUsersByName(searchTerm.trim());
      }
      setResults(found.filter(u => u.uid !== myUid));
      if (found.length === 0) setSearchError('No users found.');
    } catch (e) {
      setSearchError('Search failed. Check your connection.');
    }
    setSearching(false);
  };

  const renderUser = useCallback((u, label) => {
    const isFriend = existingFriends.some(f => f.uid === u.uid);
    return (
      <div key={u.uid} className="af-result-item">
        <SearchAvatar user={u} />
        <div className="af-user-info">
          <div className="af-name">{label || u.name}</div>
          <div className="af-phone">{u.phone}</div>
        </div>
        <AddButton
          uid={u.uid}
          myUid={myUid}
          myProfile={myProfile}
          isFriend={isFriend}
        />
      </div>
    );
  }, [myUid, myProfile, existingFriends]); // eslint-disable-line react-hooks/exhaustive-deps

  return (
    <div className="af-container">
      <div className="af-header">
        <button className="af-back" onClick={onBack}>←</button>
        <h2>Add Friend</h2>
      </div>

      {/* Contact Suggestions */}
      {(preloadedLoading || preloadedSuggestions.length > 0) && (
        <div className="af-section">
          <span className="af-label">People you may know</span>
          {preloadedLoading ? (
            <div className="af-skeleton-list">
              {[1, 2, 3].map(i => (
                <div key={i} className="af-skeleton-item">
                  <div className="af-skeleton-avatar" />
                  <div className="af-skeleton-info">
                    <div className="af-skeleton-line af-skeleton-name" />
                    <div className="af-skeleton-line af-skeleton-phone" />
                  </div>
                  <div className="af-skeleton-btn" />
                </div>
              ))}
            </div>
          ) : (
            <div className="af-results-scroll">
              {preloadedSuggestions.map(u => renderUser(u, u.contactName || u.name))}
            </div>
          )}
        </div>
      )}

      {/* Search */}
      <div className="af-section">
        <span className="af-label">Search by name or phone</span>
        <div className="af-search-row">
          <input
            className="af-input"
            type="text"
            placeholder="Name or phone number…"
            value={searchTerm}
            onChange={e => setSearchTerm(e.target.value)}
            onKeyDown={e => e.key === 'Enter' && handleSearch()}
          />
          <button className="af-search-btn" onClick={handleSearch} disabled={searching}>
            {searching ? '…' : 'Search'}
          </button>
        </div>
        {searchError && <div className="af-no-results">{searchError}</div>}
        {results.length > 0 && (
          <div className="af-results">
            {results.map(u => renderUser(u))}
          </div>
        )}
      </div>

      <div className="af-info">
        <span>💡</span>
        <span>A friend request will be sent. They need to accept before you're connected.</span>
      </div>
    </div>
  );
};

export default AddFriend;
