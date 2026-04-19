import React, { useState, useRef, useEffect } from 'react';
import './EditProfile.css';
import { toTitleCase } from '../../utils/titleCase';

const avatarColor = (name) => {
  const colors = ['#667eea','#f093fb','#f5576c','#4facfe','#43e97b','#fa709a','#a18cd1','#fda085'];
  return colors[(name?.charCodeAt(0) || 0) % colors.length];
};

const EpAvatar = ({ photo, email, name }) => {
  const [imgErr, setImgErr] = useState(false);
  const src = photo && !imgErr ? photo : null;
  if (src) {
    return <img src={src} alt={name} className="ep-photo"
      referrerPolicy="no-referrer"
      onError={() => setImgErr(true)} />;
  }
  return (
    <div className="ep-avatar" style={{ background: avatarColor(name) }}>
      {name?.charAt(0)?.toUpperCase()}
    </div>
  );
};

// Authentic UPI app icons via direct URLs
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

/**
 * EditProfile modal
 * - Edit name, phone, UPI IDs
 * - Select default payment app (from installed UPI apps)
 * - Toggle "Ask each time"
 */
const EditProfile = ({ user, onSave, onClose }) => {
  const [name, setName] = useState(user.name || '');
  const [phone, setPhone] = useState(user.phone || '');
  const initUpiIds = user.upiIds?.length
    ? user.upiIds
    : [{ id: user.upi || '', label: 'Primary', active: true }];

  const [upiIds, setUpiIds] = useState(initUpiIds);
  const [newUpi, setNewUpi] = useState('');
  const [newLabel, setNewLabel] = useState('');
  const [error, setError] = useState('');
  const [saving, setSaving] = useState(false);
  const [longPressIdx, setLongPressIdx] = useState(null);

  // Unsaved changes tracking
  const [showUnsavedPopup, setShowUnsavedPopup] = useState(false);

  const isDirty = () => {
    if (name !== (user.name || '')) return true;
    if (phone !== (user.phone || '')) return true;
    if (JSON.stringify(upiIds) !== JSON.stringify(initUpiIds)) return true;
    return false;
  };

  const handleClose = () => {
    if (isDirty()) setShowUnsavedPopup(true);
    else onClose();
  };

  const lpTimer = useRef(null);
  const startLongPress = (i) => { lpTimer.current = setTimeout(() => setLongPressIdx(i), 600); };
  const cancelLongPress = () => clearTimeout(lpTimer.current);

  useEffect(() => {
    if (longPressIdx === null) return;
    const dismiss = (e) => { if (!e.target.closest?.('.upi-item')) setLongPressIdx(null); };
    document.addEventListener('mousedown', dismiss);
    document.addEventListener('touchstart', dismiss);
    return () => { document.removeEventListener('mousedown', dismiss); document.removeEventListener('touchstart', dismiss); };
  }, [longPressIdx]);

  const setActive = (idx) => { setUpiIds((prev) => prev.map((u, i) => ({ ...u, active: i === idx }))); };

  const removeUpi = (idx) => {
    if (upiIds.length === 1) { setError('You need at least one UPI ID.'); return; }
    const next = upiIds.filter((_, i) => i !== idx);
    if (upiIds[idx].active) next[0].active = true;
    setUpiIds(next);
  };

  const addUpi = () => {
    if (!newUpi.trim()) { setError('Enter a UPI ID.'); return; }
    if (upiIds.some((u) => u.id === newUpi.trim())) { setError('This UPI ID already exists.'); return; }
    setUpiIds((prev) => [...prev, { id: newUpi.trim(), label: newLabel.trim() || 'UPI', active: false }]);
    setNewUpi(''); setNewLabel(''); setError('');
  };

  const handleSave = async () => {
    if (!name.trim()) { setError('Name cannot be empty.'); return; }
    if (upiIds.length === 0) { setError('Add at least one UPI ID.'); return; }
    setSaving(true);
    const activeUpi = upiIds.find((u) => u.active) || upiIds[0];
    await onSave({
      name: name.trim(),
      phone: phone.trim(),
      upiIds,
      upi: activeUpi.id,
    });
    setSaving(false);
    onClose();
  };

  return (
    <div className="ep-overlay" onClick={(e) => e.target === e.currentTarget && handleClose()}>
      <div className="ep-box">
        <div className="ep-header">
          <h2>Edit Profile</h2>
          <button className="ep-close" onClick={handleClose}>×</button>
        </div>

        {/* Unsaved Changes Popup */}
        {showUnsavedPopup && (
          <div className="ep-unsaved-overlay">
            <div className="ep-unsaved-box">
              <div className="ep-unsaved-icon">✏️</div>
              <div className="ep-unsaved-title">Unsaved Changes</div>
              <div className="ep-unsaved-sub">You have unsaved changes. What would you like to do?</div>
              <div className="ep-unsaved-actions">
                <button className="ep-unsaved-discard" onClick={onClose}>Discard</button>
                <button className="ep-unsaved-keep" onClick={() => setShowUnsavedPopup(false)}>Keep Editing</button>
                <button className="ep-unsaved-save" onClick={() => { setShowUnsavedPopup(false); handleSave(); }}>Save</button>
              </div>
            </div>
          </div>
        )}
        <div className="ep-avatar-row">
          <EpAvatar photo={user.photo} email={user.email} name={name || user.name} />
          <div className="ep-email">{user.email}</div>
        </div>

        <div className="ep-field">
          <label>Name</label>
          <input type="text" value={name} onChange={(e) => setName(toTitleCase(e.target.value))} placeholder="Your name" />
        </div>

        <div className="ep-field">
          <label>Mobile Number</label>
          <input type="tel" value={phone} maxLength={10} onChange={(e) => setPhone(e.target.value)} placeholder="XXXXXXXXXX" />
        </div>

        <div className="ep-field">
          <label>UPI IDs</label>
          <div className="upi-list">
            {upiIds.map((u, i) => (
              <div key={i} className={`upi-item ${u.active ? 'active' : ''}`}
                onMouseDown={() => startLongPress(i)} onMouseUp={cancelLongPress}
                onMouseLeave={cancelLongPress} onTouchStart={() => startLongPress(i)} onTouchEnd={cancelLongPress}
              >
                <div className="upi-item-left" onClick={() => { setLongPressIdx(null); setActive(i); }}>
                  <div className={`upi-radio ${u.active ? 'on' : ''}`} />
                  <div>
                    <div className="upi-id">{u.id}</div>
                    <div className="upi-label">{u.label}{u.active ? ' · Active' : ''}</div>
                  </div>
                </div>
                {longPressIdx === i && (
                  <button className="upi-remove"
                    onMouseDown={(e) => e.stopPropagation()} onTouchStart={(e) => e.stopPropagation()}
                    onClick={() => { removeUpi(i); setLongPressIdx(null); }}>🗑 Delete</button>
                )}
              </div>
            ))}
          </div>

          <div className="upi-add-container">
            <div className="upi-add-row">
              <input type="text" placeholder="name@upi" value={newUpi}
                onChange={(e) => setNewUpi(e.target.value)} className="upi-add-input" />
              <input type="text" placeholder="Label (e.g. GPay)" value={newLabel}
                onChange={(e) => setNewLabel(e.target.value)} className="upi-add-label" />
              <button className="upi-add-btn" onClick={addUpi}>+ Add</button>
            </div>
            <div className="upi-info-box">
              Enter the UPI ID where you want to receive money
            </div>
          </div>
        </div>

        {error && <div className="ep-error">{error}</div>}

        <div className="ep-actions">
          <button className="ep-cancel" onClick={onClose}>Cancel</button>
          <button className="ep-save" onClick={handleSave} disabled={saving}>
            {saving ? 'Saving…' : 'Save Changes'}
          </button>
        </div>
      </div>
    </div>
  );
};

export default EditProfile;
