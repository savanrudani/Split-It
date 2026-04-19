import React, { useState, useRef, useEffect } from 'react';
import { useMySplits } from '../../hooks/useSplits';
import SplitModal from '../SplitModal/SplitModal';
import './SplitsTab.css';

const ParticipantAvatars = ({ uids = [], friends = [], user, size = 24, storedNames = {} }) => {
  const all = uids
    .filter(uid => uid !== 'me')
    .map(uid => uid === user?.uid
      ? { name: 'You', photo: user?.photo }
      : (friends.find(f => f.uid === uid) || { name: storedNames[uid] || 'Left' }));
  const colors = ['#667eea','#764ba2','#a78bfa','#43e97b','#f5576c'];
  return (
    <div className="split-avatars">
      {all.slice(0, 5).map((p, i) => {
        const initial = p.name?.charAt(0)?.toUpperCase() || '?';
        return p.photo
          ? <img key={i} src={p.photo} alt={p.name} referrerPolicy="no-referrer"
              style={{ width: size, height: size, borderRadius: '50%', objectFit: 'cover',
                border: '2px solid white', marginLeft: i > 0 ? -8 : 0, zIndex: all.length - i }} />
          : <div key={i} style={{ width: size, height: size, borderRadius: '50%',
              background: colors[i % colors.length], color: 'white',
              display: 'flex', alignItems: 'center', justifyContent: 'center',
              fontSize: size * 0.42, fontWeight: 700, flexShrink: 0,
              border: '2px solid white', marginLeft: i > 0 ? -8 : 0, zIndex: all.length - i }}>
              {initial}
            </div>;
      })}
      {all.length > 5 && (
        <div style={{ width: size, height: size, borderRadius: '50%', background: '#e8ecff',
          color: '#667eea', display: 'flex', alignItems: 'center', justifyContent: 'center',
          fontSize: 9, fontWeight: 700, border: '2px solid white', marginLeft: -8 }}>
          +{all.length - 5}
        </div>
      )}
    </div>
  );
};

const MONTHS_SHORT = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
const MONTHS = ['January','February','March','April','May','June','July','August','September','October','November','December'];

const SplitsTab = ({ friends, user, onEditSplit, onDeleteSplit, processing = false }) => {
  const now = new Date();
  const [selMonth, setSelMonth] = useState(now.getMonth());
  const [selYear,  setSelYear]  = useState(now.getFullYear());
  const [editTarget, setEditTarget] = useState(null);
  const [activeMenu, setActiveMenu] = useState(null);

  // Auto-advance to current month when the calendar rolls over
  useEffect(() => {
    const checkMonth = () => {
      const n = new Date();
      setSelMonth(prev => {
        if (prev !== n.getMonth()) return n.getMonth();
        return prev;
      });
      setSelYear(prev => {
        if (prev !== n.getFullYear()) return n.getFullYear();
        return prev;
      });
    };
    // Check once a minute
    const id = setInterval(checkMonth, 60_000);
    return () => clearInterval(id);
  }, []);

  // Fetch only the selected month's splits from Firestore
  const [splits, loading] = useMySplits(user?.uid, selMonth, selYear);

  const lpTimer = useRef(null);

  const startLongPress = (id) => {
    lpTimer.current = setTimeout(() => setActiveMenu(id), 500);
  };
  const cancelLongPress = () => clearTimeout(lpTimer.current);

  const nowMonth = now.getMonth();
  const nowYear  = now.getFullYear();
  const isNextMonthDisabled = selMonth === nowMonth && selYear === nowYear;
  const isNextYearDisabled  = selYear >= nowYear;

  const prevMonth = () => {
    if (selMonth === 0) { setSelMonth(11); setSelYear(y => y - 1); }
    else setSelMonth(m => m - 1);
  };
  const nextMonth = () => {
    if (isNextMonthDisabled) return;
    if (selMonth === 11) { setSelMonth(0); setSelYear(y => y + 1); }
    else setSelMonth(m => m + 1);
  };
  const prevYear = () => setSelYear(y => y - 1);
  const nextYear = () => { if (!isNextYearDisabled) setSelYear(y => y + 1); };

  return (
    <div className="splits-tab" onClick={() => setActiveMenu(null)}>
      <div className="splits-sticky-header">
        <div className="tab-header">My Splits</div>

        {/* Month + Year navigator */}
        <div className="et-nav-row" style={{ padding: '0 0 8px' }}>
          <div className="et-nav-pill">
            <button className="et-nav-btn" onClick={prevMonth}>&#8249;</button>
            <span className="et-nav-label">{MONTHS_SHORT[selMonth]}</span>
            <button className="et-nav-btn" onClick={nextMonth}
              disabled={isNextMonthDisabled}
              style={{ opacity: isNextMonthDisabled ? 0.3 : 1 }}>&#8250;</button>
          </div>
          <div className="et-nav-pill">
            <button className="et-nav-btn" onClick={prevYear}>&#8249;</button>
            <span className="et-nav-label">{selYear}</span>
            <button className="et-nav-btn" onClick={nextYear}
              disabled={isNextYearDisabled}
              style={{ opacity: isNextYearDisabled ? 0.3 : 1 }}>&#8250;</button>
          </div>
        </div>
      </div>

      <div className="splits-scroll-content">
        {loading && <div className="tab-loading">Loading…</div>}
        {!loading && splits.length === 0 && (
          <div className="tab-empty">
            <div style={{ fontSize: 48 }}>🧾</div>
            <p>No splits in {MONTHS[selMonth]} {selYear}.</p>
          </div>
        )}

        <div className="splits-list">
        {splits.map((split) => {
          const isCreator = split.createdBy === user.uid;
          const myShare = split.splitDetails?.[user.uid] || split.splitDetails?.['me'] || 0;
          const othersTotal = split.total - myShare;
          // Build uid→name map for all participants.
          // Priority: 1) live friends list  2) allParticipants stored at split creation time  3) 'Left'
          // allParticipants is an array of NAME strings (e.g. ['Raj', 'You']).
          // participants is an array of UIDs (e.g. ['uid123', 'me']).
          // We match them positionally after excluding yourself.
          const storedNameMap = {};
          const otherUids = (split.participants || []).filter(u => u !== user.uid && u !== 'me');
          // Build a name→uid map from live friends for reverse lookup
          const friendByName = {};
          friends.forEach(f => { friendByName[f.name] = f; });
          // allParticipants names that are NOT 'You' — these map to otherUids positionally
          const storedOtherNames = (split.allParticipants || []).filter(n => n !== 'You' && n !== user.name);
          otherUids.forEach((uid, i) => {
            const liveFriend = friends.find(f => f.uid === uid);
            if (liveFriend) {
              storedNameMap[uid] = liveFriend.name; // always prefer live name
            } else if (storedOtherNames[i]) {
              storedNameMap[uid] = storedOtherNames[i]; // stored name at creation time
            } else {
              storedNameMap[uid] = 'Left'; // removed user with no stored name
            }
          });
          const participantNames = otherUids
            .map(uid => storedNameMap[uid] || 'Left');
          const isMenuOpen = activeMenu === split.id;

          return (
            <div
              key={split.id}
              className={`split-item ${isMenuOpen ? 'split-item-active' : ''}`}
              onMouseDown={() => startLongPress(split.id)}
              onMouseUp={cancelLongPress}
              onMouseLeave={cancelLongPress}
              onTouchStart={() => startLongPress(split.id)}
              onTouchEnd={cancelLongPress}
              onTouchMove={cancelLongPress}
              onClick={(e) => e.stopPropagation()}
            >
              <div className="split-item-header">
                <span className="split-item-name">🧾 <span className="split-name-highlight">{split.splitName || 'Split'}</span></span>
                <span className="split-item-total">₹{Number(split.total).toFixed(2)}</span>
              </div>
              {!isCreator && split.createdByName && (
                <div className="split-item-creator">Created by {split.createdByName}</div>
              )}
              {split.createdAt && (
                <div className="split-item-time">
                  {(() => {
                    const d = split.createdAt?.toDate ? split.createdAt.toDate() : new Date(split.createdAt);
                    return d.toLocaleString('en-IN', { day: 'numeric', month: 'short', year: 'numeric', hour: '2-digit', minute: '2-digit', hour12: true });
                  })()}
                </div>
              )}
              {participantNames.length > 0 && (
                <div className="split-participants-row">
                  <ParticipantAvatars uids={split.participants || []} friends={friends} user={user} storedNames={storedNameMap} />
                  <span className="split-participants-names">{participantNames.join(', ')}</span>
                </div>
              )}
              <div className="split-item-row">
                <span>Your share</span>
                <span>₹{myShare.toFixed(2)}</span>
              </div>
              {isCreator && othersTotal > 0 && (
                <div className="split-item-row owed">
                  <span>To take from others</span>
                  <span>₹{othersTotal.toFixed(2)}</span>
                </div>
              )}
              {split.note && (
                <div className="split-item-note">💬 {split.note}</div>
              )}
              {split.items?.length > 0 && (
                <ul className="split-item-items">
                  {split.items.map((item, i) => (
                    <li key={i}><span>{item.name}</span><span>₹{Number(item.price).toFixed(2)}</span></li>
                  ))}
                </ul>
              )}

              {/* Long-press action menu — Edit + Delete for creator */}
              {isMenuOpen && isCreator && (
                <div className="split-lp-menu" onClick={(e) => e.stopPropagation()}>
                  <button className="split-lp-btn edit" onClick={() => { setActiveMenu(null); setEditTarget(split); }}>✏️ Edit</button>
                  <button className="split-lp-btn delete" onClick={() => { setActiveMenu(null); onDeleteSplit(split); }}>🗑️ Delete</button>
                </div>
              )}

              {/* Long-press hint for non-creators */}
              {isMenuOpen && !isCreator && (
                <div className="split-lp-menu">
                  <span className="split-lp-hint">Only the creator can edit or delete</span>
                </div>
              )}
            </div>
          );
        })}
        </div>
      </div>

      {editTarget && (
        <SplitModal
          friends={friends}
          initialData={{
            ...editTarget,
            allParticipants: (editTarget.participants || [])
              .map((uid, i) => {
                if (uid === user.uid) return 'You';
                const liveName = friends.find((f) => f.uid === uid)?.name;
                if (liveName) return liveName;
                // Fallback: use stored name from allParticipants saved at split creation
                return editTarget.allParticipants?.[i] || '?';
              }),
          }}
          onSplit={async (newData) => { await onEditSplit(editTarget, newData); setEditTarget(null); }}
          onClose={() => setEditTarget(null)}
          isEdit
        />
      )}

    </div>
  );
};

export default SplitsTab;
