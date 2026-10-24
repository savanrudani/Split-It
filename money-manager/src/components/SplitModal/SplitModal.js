import React, { useState } from 'react';
import './SplitModal.css';
import { toTitleCase } from '../../utils/titleCase';

const avatarColor = (name) => {
  const colors = ['#667eea','#764ba2','#a78bfa','#5b6ee1','#8b5cf6','#6d28d9','#7c3aed','#4f46e5'];
  return colors[(name?.charCodeAt(0) || 0) % colors.length];
};

const FriendAvatar = ({ friend, size = 38 }) => {
  const [imgErr, setImgErr] = useState(false);
  const initial = friend.name?.charAt(0)?.toUpperCase() || '?';
  if (friend.photo && !imgErr) {
    return (
      <img src={friend.photo} alt={friend.name} onError={() => setImgErr(true)}
        style={{ width: size, height: size, borderRadius: '50%', objectFit: 'cover', flexShrink: 0 }} />
    );
  }
  return (
    <div style={{
      width: size, height: size, borderRadius: '50%',
      background: avatarColor(friend.name), color: 'white',
      display: 'flex', alignItems: 'center', justifyContent: 'center',
      fontSize: size * 0.42, fontWeight: 700, flexShrink: 0,
    }}>{initial}</div>
  );
};

const UserAvatar = ({ user, size = 22 }) => {
  const [imgErr, setImgErr] = useState(false);
  const initial = user?.name?.charAt(0)?.toUpperCase() || 'Y';
  if (user?.photo && !imgErr) {
    return (
      <img src={user.photo} alt={user.name} onError={() => setImgErr(true)}
        referrerPolicy="no-referrer"
        style={{ width: size, height: size, borderRadius: '50%', objectFit: 'cover', flexShrink: 0 }} />
    );
  }
  return (
    <div style={{
      width: size, height: size, borderRadius: '50%',
      background: 'linear-gradient(135deg, #667eea, #764ba2)', color: 'white',
      display: 'flex', alignItems: 'center', justifyContent: 'center',
      fontSize: size * 0.42, fontWeight: 700, flexShrink: 0,
    }}>{initial}</div>
  );
};

const useCalcLogic = () => {
  const [display, setDisplay] = useState('0');
  const [expr, setExpr] = useState('');
  const [justEvaled, setJustEvaled] = useState(false);

  const press = (key) => {
    if (key === 'C') { setDisplay('0'); setExpr(''); setJustEvaled(false); return; }
    if (key === '⌫') { setDisplay(d => d.length > 1 ? d.slice(0, -1) : '0'); setJustEvaled(false); return; }
    if (key === '%') { const v = parseFloat(display); if (!isNaN(v)) setDisplay(String(parseFloat((v / 100).toFixed(10)).toString())); return; }
    if (key === '+/-') { setDisplay(d => d.startsWith('-') ? d.slice(1) : (d === '0' ? '0' : '-' + d)); return; }
    const isOp = ['+', '−', '×', '÷'].includes(key);
    if (isOp) {
      setExpr(prev => justEvaled ? display + ' ' + key + ' ' : prev + display + ' ' + key + ' ');
      setJustEvaled(false);
      setDisplay('0');
      return;
    }
    if (key === '=') {
      if (!expr) return;
      try {
        const fullExpr = expr + display;
        const safe = fullExpr.replace(/÷/g, '/').replace(/×/g, '*').replace(/−/g, '-');
        // eslint-disable-next-line no-new-func
        const result = Function('"use strict"; return (' + safe + ')')();
        if (!isFinite(result)) { setDisplay('Error'); setExpr(''); return; }
        setExpr(fullExpr + ' =');
        setDisplay(parseFloat(result.toFixed(10)).toString());
        setJustEvaled(true);
      } catch { setDisplay('Error'); setExpr(''); }
      return;
    }
    if (key === '.') { if (justEvaled) { setDisplay('0.'); setExpr(''); setJustEvaled(false); return; } setDisplay(d => d.includes('.') ? d : d + '.'); return; }
    if (justEvaled) { setDisplay(key); setExpr(''); setJustEvaled(false); return; }
    setDisplay(d => d === '0' ? key : d + key);
  };

  return { display, expr, press };
};

const GeneralCalc = () => {
  const [open, setOpen] = useState(false);
  const { display, expr, press } = useCalcLogic();
  const rows = [
    ['C', '+/-', '%', '÷'],
    ['7', '8', '9', '×'],
    ['4', '5', '6', '−'],
    ['1', '2', '3', '+'],
    ['⌫', '0', '.', '='],
  ];
  return (
    <div className="gen-calc-wrap">
      <button type="button" className={`gen-calc-toggle ${open ? 'active' : ''}`} onClick={() => setOpen(v => !v)}>
        <span>🧮</span><span>Calculator</span>
        <span className="gen-calc-chevron">{open ? '▲' : '▼'}</span>
      </button>
      {open && (
        <div className="gen-calc-body">
          <div className="calc-expr">{expr || '\u00a0'}</div>
          <div className="calc-display">{display}</div>
          <div className="calc-grid">
            {rows.map((row, ri) => (
              <div key={ri} className="calc-row">
                {row.map(k => (
                  <button key={k} type="button"
                    className={`calc-key ${['+','−','×','÷'].includes(k) ? 'op' : k === '=' ? 'eq' : ['C','+/-','%','⌫'].includes(k) ? 'fn' : ''}`}
                    onClick={() => press(k)}>{k}</button>
                ))}
              </div>
            ))}
          </div>
        </div>
      )}
    </div>
  );
};

const SplitModal = ({ friends, onSplit, onClose, initialData, isEdit, preSelectedFriends, onRegisterBack, user }) => {
  // step: 'friends' → 'form' → 'preview'
  const [step, setStep] = useState(isEdit ? 'form' : 'friends');

  const [selected, setSelected] = useState(() => {
    if (initialData?.allParticipants) {
      return friends.filter((f) => initialData.allParticipants.includes(f.name) && f.name !== 'You');
    }
    if (preSelectedFriends?.length) return preSelectedFriends;
    return [];
  });
  const [friendSearch, setFriendSearch] = useState('');

  const [items, setItems] = useState(
    initialData?.items?.length ? initialData.items : [{ name: '', price: '' }]
  );
  const [manualTotal, setManualTotal] = useState(
    initialData && !initialData.items?.length ? String(initialData.total || '') : ''
  );
  const [useItems, setUseItems] = useState(initialData ? (initialData.items?.length > 0) : false);
  const [splitType, setSplitType] = useState(initialData?.splitType || 'equal');
  const [customAmounts, setCustomAmounts] = useState({});
  const [extraAmounts, setExtraAmounts] = useState({});
  const [splitName, setSplitName] = useState(initialData?.splitName || '');
  const [note, setNote] = useState(initialData?.note || '');
  const [error, setError] = useState('');
  const [loading, setLoading] = useState(false);
  const [previewData, setPreviewData] = useState(null);

  const me = { uid: 'me', name: 'You' };
  const participants = [...selected, me];
  const itemsTotal = items.reduce((s, i) => s + (parseFloat(i.price) || 0), 0);
  const total = useItems ? itemsTotal : parseFloat(manualTotal) || 0;
  const equalShare = participants.length > 0 ? total / participants.length : 0;

  // Register step-aware back handler with parent (for Android back button)
  React.useEffect(() => {
    onRegisterBack?.(() => {
      if (step === 'preview') { setStep('form'); return; }
      if (step === 'form' && !isEdit) { setError(''); setStep('friends'); return; }
      onClose(); // friends step or edit mode → close
    });
  }, [step, isEdit, onClose, onRegisterBack]); // eslint-disable-line react-hooks/exhaustive-deps

  const filteredFriends = friends.filter(f =>
    f.name?.toLowerCase().includes(friendSearch.toLowerCase())
  );

  const toggleFriend = (f) => {
    setSelected((prev) =>
      prev.some((s) => s.uid === f.uid) ? prev.filter((s) => s.uid !== f.uid) : [...prev, f]
    );
  };

  const handleItemChange = (idx, field, val) => {
    const next = [...items];
    next[idx] = { ...next[idx], [field]: val };
    setItems(next);
  };

  const handlePreview = () => {
    setError('');
    if (!splitName.trim())     { setError('Give this split a name.'); return; }
    if (total <= 0)            { setError('Enter a valid total amount.'); return; }
    if (selected.length === 0) { setError('Select at least one friend.'); return; }

    let splitDetails = {};
    if (splitType === 'equal') {
      participants.forEach((p) => { splitDetails[p.uid] = equalShare; });
    } else if (splitType === 'custom+equal') {
      const totalExtra = participants.reduce((sum, p) => sum + (parseFloat(extraAmounts[p.uid]) || 0), 0);
      if (totalExtra > total) { setError(`Extra amounts (₹${totalExtra.toFixed(2)}) exceed total (₹${total.toFixed(2)}).`); return; }
      const remainder = total - totalExtra;
      const equalPart = remainder / participants.length;
      participants.forEach((p) => { splitDetails[p.uid] = (parseFloat(extraAmounts[p.uid]) || 0) + equalPart; });
    } else {
      const lockedTotal = participants.reduce((sum, p) => { const v = parseFloat(customAmounts[p.uid]); return sum + (isNaN(v) ? 0 : v); }, 0);
      const unfilled = participants.filter(p => { const v = parseFloat(customAmounts[p.uid]); return isNaN(v) || customAmounts[p.uid] === ''; });
      const autoShare = unfilled.length > 0 ? Math.max(0, (total - lockedTotal) / unfilled.length) : 0;
      let sum = 0;
      participants.forEach((p) => {
        const typed = parseFloat(customAmounts[p.uid]);
        const amt = (isNaN(typed) || customAmounts[p.uid] === '') ? autoShare : typed;
        splitDetails[p.uid] = amt; sum += amt;
      });
      if (Math.abs(sum - total) > 0.01) { setError(`Amounts must add up to ₹${total.toFixed(2)}. Currently ₹${sum.toFixed(2)}.`); return; }
    }

    setPreviewData({ splitName: splitName.trim(), note: note.trim(), items: useItems ? items.filter((i) => i.name || i.price) : [], total, participants, splitType, splitDetails });
    setStep('preview');
  };

  const handleConfirm = async () => {
    setLoading(true);
    try {
      // Race against a 13 s timeout — prevents the button being frozen forever
      // if a Firestore write or FCM call hangs (global spinner clears at 12 s)
      await Promise.race([
        onSplit(previewData),
        new Promise((_, reject) =>
          setTimeout(() => reject(new Error('timeout')), 13000)
        ),
      ]);
    } catch (e) {
      setError('Failed to save split. Try again.');
      setStep('form');
    } finally {
      // Always clear the local loading state, even when step changes or timeout fires
      setLoading(false);
    }
  };

  // ── Step 1: Friend selector ──────────────────────────────────────────────
  if (step === 'friends') {
    return (
      <div className="modal-overlay" onClick={(e) => e.target === e.currentTarget && onClose()}>
        <div className="modal-box modal-box-friends">
          <div className="modal-header-accent" />
          <div className="modal-header">
            <h2>Select Friends</h2>
          </div>

          {/* Scrollable area: search + list */}
          <div className="sm-friends-scroll">
            <div className="sm-field" style={{ marginTop: 16 }}>
              <div className="sm-search-wrap">
                <span className="sm-search-icon">🔍</span>
                <input className="sm-search" type="text" placeholder="Search friends…"
                  value={friendSearch} onChange={(e) => setFriendSearch(e.target.value)} />
              </div>
              <div className="sm-friends-list">
                {filteredFriends.length === 0 && <div className="sm-no-friends">No friends found</div>}
                {filteredFriends.map((f) => {
                  const isSel = selected.some((s) => s.uid === f.uid);
                  return (
                    <div key={f.uid} className={`sm-friend-row ${isSel ? 'selected' : ''}`} onClick={() => toggleFriend(f)}>
                      <div className="sm-friend-av">
                        <FriendAvatar friend={f} size={40} />
                        {isSel && <div className="sm-friend-check">✓</div>}
                      </div>
                      <span className="sm-friend-name">{f.name}</span>
                      <div className={`sm-friend-tick ${isSel ? 'on' : ''}`} />
                    </div>
                  );
                })}
              </div>
            </div>

            {selected.length > 0 && (
              <div className="sm-sel-chips">
                {selected.map((f) => (
                  <div key={f.uid} className="sm-sel-chip">
                    <FriendAvatar friend={f} size={24} />
                    <span>{f.name}</span>
                  </div>
                ))}
              </div>
            )}
          </div>

          {/* Fixed bottom actions */}
          <div className="sm-friends-actions">
            <button className="sm-cancel-btn" onClick={onClose}>Cancel</button>
            <button className="sm-confirm-btn" onClick={() => { if (selected.length === 0) return; setStep('form'); }}
              disabled={selected.length === 0}>
              Next ({selected.length}) →
            </button>
          </div>
        </div>
      </div>
    );
  }

  // ── Step 3: Preview ──────────────────────────────────────────────────────
  if (step === 'preview' && previewData) {
    const { splitDetails, participants: parts, total: t, splitName: sn, items: itms, note: pNote } = previewData;
    return (
      <div className="modal-overlay" onClick={(e) => e.target === e.currentTarget && onClose()}>
        <div className="modal-box">
          <div className="modal-header-accent" />
          <div className="modal-header"><h2>Preview Split</h2></div>

          <div className="preview-name">🧾 {sn}</div>
          {pNote ? <div className="preview-note">💬 {pNote}</div> : null}

          {itms.length > 0 && (
            <ul className="preview-items">
              {itms.map((item, i) => (
                <li key={i}><span>{item.name}</span><span>₹{Number(item.price).toFixed(2)}</span></li>
              ))}
            </ul>
          )}

          <div className="preview-total-row"><span>Total</span><span>₹{t.toFixed(2)}</span></div>

          <div className="preview-shares">
            {parts.map((p) => (
              <div key={p.uid} className={`preview-share-row ${p.uid === 'me' ? 'you' : ''}`}>
                <span>{p.uid === 'me' ? 'You' : p.name}</span>
                <span>₹{Number(splitDetails[p.uid]).toFixed(2)}</span>
              </div>
            ))}
          </div>

          {error && <div className="modal-error">{error}</div>}

          <div className="modal-actions" style={{ marginTop: 20 }}>
            <button className="sm-cancel-btn" onClick={() => setStep('form')}>← Edit</button>
            <button className="sm-confirm-btn" onClick={handleConfirm} disabled={loading}>
              {loading ? 'Sending…' : isEdit ? 'Save Changes' : 'Confirm & Send'}
            </button>
          </div>
        </div>
      </div>
    );
  }

  // ── Step 2: Split form ───────────────────────────────────────────────────
  return (
    <div className="modal-overlay" onClick={(e) => e.target === e.currentTarget && onClose()}>
      <div className="modal-box">
        <div className="modal-header-accent" />
        <div className="modal-header">
          {!isEdit && (
            <button className="sm-back-btn" onClick={() => { setError(''); setStep('friends'); }}>←</button>
          )}
          <h2>{isEdit ? 'Edit Split' : 'Create Group Split'}</h2>
        </div>

        {/* Selected friends summary (read-only) */}
        {!isEdit && (
          <div className="sm-sel-chips sm-sel-chips-form">
            {selected.map((f) => (
              <div key={f.uid} className="sm-sel-chip">
                <FriendAvatar friend={f} size={22} />
                <span>{f.name}</span>
              </div>
            ))}
            <div className="sm-sel-chip sm-sel-chip-you">
              <UserAvatar user={user} size={22} />
              <span>You</span>
            </div>
          </div>
        )}

        <div className="sm-field">
          <label className="sm-label">Split Name</label>
          <input className="sm-input" type="text"
            value={splitName} onChange={(e) => setSplitName(toTitleCase(e.target.value))} />
        </div>

        <div className="sm-field">
          <label className="sm-label">Note <span className="sm-optional">(optional)</span></label>
          <input className="sm-input" type="text"
            value={note} onChange={(e) => setNote(e.target.value)} />
        </div>

        <div className="sm-seg">
          <button className={useItems ? 'active' : ''} onClick={() => setUseItems(true)}>By Items</button>
          <button className={!useItems ? 'active' : ''} onClick={() => setUseItems(false)}>Total Only</button>
        </div>

        {useItems ? (
          <div className="sm-field">
            <label className="sm-label">Items</label>
            {items.map((item, i) => (
              <div key={i} className="sm-item-wrap">
                <div className="sm-item-row">
                  <input type="text" placeholder="Item name" value={item.name}
                    onChange={(e) => handleItemChange(i, 'name', toTitleCase(e.target.value))} />
                  <input type="number" placeholder="₹" min="0" value={item.price}
                    onChange={(e) => handleItemChange(i, 'price', e.target.value)} />
                  {items.length > 1 && (
                    <button className="sm-rm" onClick={() => setItems(items.filter((_, j) => j !== i))}>×</button>
                  )}
                </div>
              </div>
            ))}
            <button className="sm-add-item" onClick={() => setItems([...items, { name: '', price: '' }])}>+ Add Item</button>
          </div>
        ) : (
          <div className="sm-field">
            <label className="sm-label">Total Amount</label>
            <div className="sm-input-row">
              <input className="sm-input" type="number" placeholder="₹ Enter total"
                value={manualTotal} min="0" onChange={(e) => setManualTotal(e.target.value)} />
            </div>
          </div>
        )}

        {total > 0 && <div className="sm-total-badge">Total: ₹{total.toFixed(2)}</div>}

        <div className="sm-seg sm-seg-3">
          <button className={splitType === 'equal' ? 'active' : ''} onClick={() => setSplitType('equal')}>Equal</button>
          <button className={splitType === 'custom' ? 'active' : ''} onClick={() => setSplitType('custom')}>Custom</button>
          <button className={splitType === 'custom+equal' ? 'active' : ''} onClick={() => setSplitType('custom+equal')}>Extra+Equal</button>
        </div>

        {splitType === 'equal' && total > 0 && selected.length > 0 && (
          <div className="sm-equal-note">
            {participants.length} people · Each pays ₹{equalShare.toFixed(2)}
          </div>
        )}

        {splitType === 'custom+equal' && (
          <div className="sm-field">
            <div className="sm-ceq-hint">Enter extra amount charged to specific people. The rest splits equally among everyone.</div>
            {(() => {
              const totalExtra = participants.reduce((sum, p) => sum + (parseFloat(extraAmounts[p.uid]) || 0), 0);
              const remainder = Math.max(0, total - totalExtra);
              const equalPart = participants.length > 0 ? remainder / participants.length : 0;
              return (
                <>
                  {participants.map((p) => {
                    const extra = parseFloat(extraAmounts[p.uid]) || 0;
                    return (
                      <div key={p.uid} className="sm-ceq-row">
                        <span className="sm-ceq-name">{p.uid === 'me' ? 'You' : p.name}</span>
                        <div className="sm-ceq-inputs">
                          <input type="number" placeholder="Extra ₹" min="0"
                            value={extraAmounts[p.uid] || ''}
                            onChange={(e) => setExtraAmounts(prev => ({ ...prev, [p.uid]: e.target.value }))} />
                          <span className="sm-ceq-total">= ₹{(extra + equalPart).toFixed(2)}</span>
                        </div>
                      </div>
                    );
                  })}
                  <div className="sm-custom-remaining" style={{ color: totalExtra > total ? '#e74c3c' : '#27ae60' }}>
                    {totalExtra > total ? `⚠ Extra (₹${totalExtra.toFixed(2)}) exceeds total` : `₹${remainder.toFixed(2)} splits equally · ₹${equalPart.toFixed(2)} each`}
                  </div>
                </>
              );
            })()}
          </div>
        )}

        {splitType === 'custom' && (
          <div className="sm-field">
            {(() => {
              const lockedTotal = participants.reduce((sum, p) => { const v = parseFloat(customAmounts[p.uid]); return sum + (isNaN(v) ? 0 : v); }, 0);
              const unfilledCount = participants.filter(p => { const v = parseFloat(customAmounts[p.uid]); return isNaN(v) || customAmounts[p.uid] === ''; }).length;
              const autoShare = unfilledCount > 0 ? Math.max(0, (total - lockedTotal) / unfilledCount) : 0;
              return participants.map((p) => {
                const typed = customAmounts[p.uid];
                const isEmpty = typed === '' || typed === undefined;
                return (
                  <div key={p.uid} className="sm-custom-row">
                    <span>{p.uid === 'me' ? 'You' : p.name}</span>
                    <input type="number" min="0"
                      placeholder={isEmpty && total > 0 ? `₹${autoShare.toFixed(2)} (auto)` : '₹'}
                      value={isEmpty ? '' : typed}
                      onChange={(e) => setCustomAmounts((prev) => ({ ...prev, [p.uid]: e.target.value }))} />
                  </div>
                );
              });
            })()}
            {total > 0 && (() => {
              const lockedTotal = participants.reduce((sum, p) => { const v = parseFloat(customAmounts[p.uid]); return sum + (isNaN(v) ? 0 : v); }, 0);
              const remaining = total - lockedTotal;
              return (
                <div className="sm-custom-remaining" style={{ color: Math.abs(remaining) < 0.01 ? '#27ae60' : '#667eea' }}>
                  {Math.abs(remaining) < 0.01 ? '✓ Amounts balanced' : `₹${remaining.toFixed(2)} left to assign`}
                </div>
              );
            })()}
          </div>
        )}

        {error && <div className="modal-error">{error}</div>}

        <GeneralCalc />

        <div className="modal-actions">
          <button className="sm-cancel-btn" onClick={onClose}>Cancel</button>
          <button className="sm-confirm-btn" onClick={handlePreview}>Preview →</button>
        </div>
        <div style={{ height: 16 }} />
      </div>
    </div>
  );
};

export default SplitModal;
