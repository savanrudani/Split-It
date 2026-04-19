import React, { useState, useMemo, useRef, useEffect } from 'react';
import { useMyExpenses, useYearlyExpenseTotal } from '../../hooks/useSplits';
import { saveCustomExpense, deleteCustomExpense } from '../../hooks/useFirestore';
import { updateDoc, doc, arrayUnion } from 'firebase/firestore';
import { db } from '../../firebase';
import './TransactionsTab.css';

const MONTHS = ['January','February','March','April','May','June',
                'July','August','September','October','November','December'];
const MONTHS_SHORT = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];

// Tap-safe handler: only fires if pointer didn't scroll (move < 8px)
const useTap = (onTap) => {
  const startPos = useRef(null);
  return {
    onPointerDown: (e) => { startPos.current = { x: e.clientX, y: e.clientY }; },
    onPointerUp: (e) => {
      if (!startPos.current) return;
      const dx = Math.abs(e.clientX - startPos.current.x);
      const dy = Math.abs(e.clientY - startPos.current.y);
      if (dx < 8 && dy < 8) onTap(e);
      startPos.current = null;
    },
  };
};

const ExpenseItem = ({ e, myUid }) => {
  const [open, setOpen] = useState(false);
  const [showDelete, setShowDelete] = useState(false);
  const [deleting, setDeleting] = useState(false);
  const tap = useTap(() => { if (!showDelete) setOpen(v => !v); });

  // Long-press on ANY expense to show delete
  const longPressTimer = useRef(null);
  const longPressHandlers = {
    onPointerDown: () => { longPressTimer.current = setTimeout(() => setShowDelete(true), 500); },
    onPointerUp: () => clearTimeout(longPressTimer.current),
    onPointerLeave: () => clearTimeout(longPressTimer.current),
  };

  const mergedHandlers = {
    onPointerDown: (ev) => { tap.onPointerDown(ev); longPressHandlers.onPointerDown(ev); },
    onPointerUp: (ev) => { tap.onPointerUp(ev); longPressHandlers.onPointerUp(ev); },
    onPointerLeave: (ev) => { longPressHandlers.onPointerLeave(ev); },
  };

  const handleDelete = async () => {
    setDeleting(true);
    if (e.onDeleteExpense) {
      await e.onDeleteExpense(e);
    } else {
      try {
        if (e.isCustom) {
          await deleteCustomExpense(e.id);
        } else {
          // Split expense: hide from My Expenses only, My Splits tab unaffected
          await updateDoc(doc(db, 'splits', e.id), { hiddenForExpenses: arrayUnion(myUid) });
        }
      } catch (err) { console.error(err); }
    }
    setDeleting(false);
    setShowDelete(false);
  };

  const d = e.createdAt?.toDate?.();
  const dateStr = d ? d.toLocaleDateString('en-IN', { day: 'numeric', month: 'short', year: 'numeric' }) : '';
  const hasItems = e.items?.length > 0;
  const participants = e.allParticipants || [];

  return (
    <>
      <div className="et-item" {...(showDelete ? {} : mergedHandlers)}>
        <div className="et-item-row">
          <div className="et-item-icon">{e.isCustom ? '📝' : '🧾'}</div>
          <div className="et-item-body">
            <div className="et-item-name">{e.splitName || 'Expense'}</div>
            <div className="et-item-meta">
              {e.isCustom ? 'Manual' : (e.createdByName ? `by ${e.createdByName}` : '')}
              {dateStr ? ` · ${dateStr}` : ''}
            </div>
          </div>
          <div className="et-item-right">
            <div className="et-item-amount">₹{Number(e.myShare).toFixed(2)}</div>
            <div className={`et-chevron${open ? ' open' : ''}`}>›</div>
          </div>
        </div>

        {open && !showDelete && (
          <div className="et-details" onPointerDown={(ev) => ev.stopPropagation()} onPointerUp={(ev) => ev.stopPropagation()}>
            {e.note ? (
              <div className="et-detail-row">
                <span className="et-detail-label">📌 Note</span>
                <span className="et-detail-val">{e.note}</span>
              </div>
            ) : null}
            {participants.length > 0 && (
              <div className="et-detail-row">
                <span className="et-detail-label">👥 Participants</span>
                <span className="et-detail-val">{participants.join(', ')}</span>
              </div>
            )}
            {hasItems && (
              <div className="et-items-section">
                <div className="et-detail-label" style={{ marginBottom: 4 }}>🛒 Items</div>
                {e.items.map((item, i) => (
                  <div key={i} className="et-detail-item-row">
                    <span>{item.name}</span>
                    <span>₹{Number(item.price).toFixed(2)}</span>
                  </div>
                ))}
              </div>
            )}
            {!e.isCustom && (
              <div className="et-detail-row">
                <span className="et-detail-label">💰 Total bill</span>
                <span className="et-detail-val">₹{Number(e.total).toFixed(2)}</span>
              </div>
            )}
            <div className="et-detail-row highlight">
              <span className="et-detail-label">My share</span>
              <span className="et-detail-val">₹{Number(e.myShare).toFixed(2)}</span>
            </div>
            {e.splitType && (
              <div className="et-detail-row">
                <span className="et-detail-label">Split type</span>
                <span className="et-detail-val">{e.splitType}</span>
              </div>
            )}
          </div>
        )}
      </div>

      {/* Delete confirmation */}
      {showDelete && (
        <div className="et-modal-overlay" onClick={(ev) => { if (ev.target === ev.currentTarget) setShowDelete(false); }}>
          <div className="et-modal" style={{ gap: 14 }}>
            <div style={{ fontSize: 32, textAlign: 'center' }}>🗑️</div>
            <div className="et-modal-title" style={{ textAlign: 'center' }}>Remove Expense?</div>
            <div style={{ fontSize: 13, color: '#888', textAlign: 'center' }}>
              {e.isCustom
                ? `"${e.splitName || 'This expense'}" will be permanently deleted.`
                : `"${e.splitName || 'This expense'}" will be hidden from your expenses only.`
              }
            </div>
            <div className="et-modal-actions">
              <button className="et-modal-cancel" onClick={() => setShowDelete(false)}>Cancel</button>
              <button className="et-modal-save" style={deleting ? { background: '#e74c3c', opacity: 0.7, cursor: 'not-allowed' } : { background: '#e74c3c' }} onClick={handleDelete} disabled={deleting}>
                {deleting
                  ? <span style={{ display: 'flex', alignItems: 'center', gap: 6, justifyContent: 'center' }}>
                      <span style={{ width: 14, height: 14, border: '2px solid rgba(255,255,255,0.4)', borderTopColor: 'white', borderRadius: '50%', display: 'inline-block', animation: 'spin 0.6s linear infinite' }} />
                      Removing…
                    </span>
                  : 'Remove'
                }
              </button>
            </div>
          </div>
        </div>
      )}
    </>
  );
};

const DatePickerField = ({ value, onChange }) => {
  const [open, setOpen] = useState(false);
  const today = new Date();

  // Parse current value
  const parsed = value ? new Date(value + 'T00:00:00') : today;
  const [viewYear, setViewYear] = useState(parsed.getFullYear());
  const [viewMonth, setViewMonth] = useState(parsed.getMonth());

  const selDay   = parsed.getDate();
  const selMonth = parsed.getMonth();
  const selYear  = parsed.getFullYear();

  const formatted = (iso) => {
    if (!iso) return 'Select date';
    const [y, m, d] = iso.split('-');
    return `${parseInt(d)} ${MONTHS_SHORT[parseInt(m) - 1]} ${y}`;
  };

  const daysInMonth = (y, m) => new Date(y, m + 1, 0).getDate();
  const firstDayOfWeek = (y, m) => new Date(y, m, 1).getDay(); // 0=Sun

  const prevMonth = () => {
    if (viewMonth === 0) { setViewMonth(11); setViewYear(y => y - 1); }
    else setViewMonth(m => m - 1);
  };
  const nextMonth = () => {
    const isCurrentMonth = viewMonth === today.getMonth() && viewYear === today.getFullYear();
    if (isCurrentMonth) return;
    if (viewMonth === 11) { setViewMonth(0); setViewYear(y => y + 1); }
    else setViewMonth(m => m + 1);
  };

  const selectDay = (d) => {
    const iso = `${viewYear}-${String(viewMonth + 1).padStart(2,'0')}-${String(d).padStart(2,'0')}`;
    onChange(iso);
    setOpen(false);
  };

  const days = daysInMonth(viewYear, viewMonth);
  const startOffset = firstDayOfWeek(viewYear, viewMonth);
  const isNextDisabled = viewMonth === today.getMonth() && viewYear === today.getFullYear();

  return (
    <>
      <div className="et-date-btn" onClick={() => setOpen(true)}>
        <span className="et-date-btn-icon">📅</span>
        <span className="et-date-btn-label">Date</span>
        <span className="et-date-btn-value">{formatted(value)}</span>
        <span className="et-date-btn-arrow">›</span>
      </div>

      {open && (
        <div className="et-cal-overlay" onClick={(e) => e.target === e.currentTarget && setOpen(false)}>
          <div className="et-cal-sheet">
            <div className="et-cal-header">
              <button className="et-cal-nav" onClick={prevMonth}>‹</button>
              <span className="et-cal-title">{MONTHS[viewMonth]} {viewYear}</span>
              <button className="et-cal-nav" onClick={nextMonth} disabled={isNextDisabled}
                style={{ opacity: isNextDisabled ? 0.3 : 1 }}>›</button>
            </div>

            <div className="et-cal-weekdays">
              {['Su','Mo','Tu','We','Th','Fr','Sa'].map(d => (
                <span key={d} className="et-cal-wd">{d}</span>
              ))}
            </div>

            <div className="et-cal-grid">
              {Array.from({ length: startOffset }).map((_, i) => (
                <span key={`e${i}`} />
              ))}
              {Array.from({ length: days }).map((_, i) => {
                const d = i + 1;
                const isToday = d === today.getDate() && viewMonth === today.getMonth() && viewYear === today.getFullYear();
                const isSel   = d === selDay && viewMonth === selMonth && viewYear === selYear;
                const isFuture = new Date(viewYear, viewMonth, d) > today;
                return (
                  <button key={d}
                    className={`et-cal-day${isSel ? ' sel' : ''}${isToday ? ' today' : ''}${isFuture ? ' disabled' : ''}`}
                    onClick={() => !isFuture && selectDay(d)}
                    disabled={isFuture}
                  >{d}</button>
                );
              })}
            </div>

            <button className="et-cal-cancel" onClick={() => setOpen(false)}>Cancel</button>
          </div>
        </div>
      )}
    </>
  );
};

const ExpenseTracker = ({ myUid, processing, setProcessing, selMonth, setSelMonth, selYear, setSelYear }) => {
  const [showAddModal, setShowAddModal] = useState(false);
  const [addName, setAddName] = useState('');
  const [addAmount, setAddAmount] = useState('');
  const [addNote, setAddNote] = useState('');
  const [addDate, setAddDate] = useState(() => new Date().toISOString().slice(0, 10));
  const [addLoading, setAddLoading] = useState(false);

  // Fetch only this month's expenses from Firestore
  const [expenses, loading] = useMyExpenses(myUid, selMonth, selYear);
  const yearTotal = useYearlyExpenseTotal(myUid, selYear);

  const total = useMemo(() => expenses.reduce((s, e) => s + (e.myShare || 0), 0), [expenses]);

  const handleAddExpense = async () => {
    if (!addName.trim() || !addAmount || Number(addAmount) <= 0) return;
    setAddLoading(true);
    try {
      await saveCustomExpense(myUid, { name: addName.trim(), amount: addAmount, note: addNote.trim(), date: addDate });
      setAddName(''); setAddAmount(''); setAddNote('');
      setAddDate(new Date().toISOString().slice(0, 10));
      setShowAddModal(false);
    } catch (e) { console.error(e); }
    setAddLoading(false);
  };

  const handleDeleteExpense = async (e) => {
    if (setProcessing) setProcessing(true);
    try {
      if (e.isCustom) {
        await deleteCustomExpense(e.id);
      } else {
        await updateDoc(doc(db, 'splits', e.id), { hiddenForExpenses: arrayUnion(myUid) });
      }
    } catch (err) { console.error(err); }
    if (setProcessing) setProcessing(false);
  };

  return (
    <div className="expense-tracker-content">
      {/* Fixed summary card */}
      <div className="et-summary-card">
        <div className="et-summary-row" style={{ flex: 1, justifyContent: 'center' }}>
          <div className="et-summary-col">
            <span className="et-total-tag">Month Total</span>
            <span className="et-total-amount">₹{total.toFixed(2)}</span>
            <span className="et-total-period">{MONTHS_SHORT[selMonth]} {selYear}</span>
          </div>
          <div className="et-summary-divider" />
          <div className="et-summary-col">
            <span className="et-total-tag">Year Total</span>
            <span className="et-total-amount">₹{yearTotal.toFixed(2)}</span>
            <span className="et-total-period">{selYear}</span>
          </div>
        </div>
      </div>

      {/* Scrollable expense list */}
      <div className="et-list-scroll">
        {loading && <div className="et-empty">Loading…</div>}
        {!loading && expenses.length === 0 && (
          <div className="et-empty">No expenses in {MONTHS_SHORT[selMonth]}.</div>
        )}
        <div className="et-list">
          {expenses.map((e) => <ExpenseItem key={e.id} e={{...e, onDeleteExpense: handleDeleteExpense}} myUid={myUid} />)}
        </div>
      </div>

      {/* Fixed bottom add button */}
      <div className="et-add-bar">
        <button className="et-add-btn-large" onClick={() => setShowAddModal(true)}>+ Add Expense</button>
      </div>


      {/* Add Expense Modal */}
      {showAddModal && (
        <div className="et-modal-overlay" onClick={(ev) => { if (ev.target === ev.currentTarget) setShowAddModal(false); }}>
          <div className="et-modal">
            <div className="et-modal-title">📝 Add Expense</div>
            <input className="et-modal-input" type="text" placeholder="Expense name *"
              value={addName} onChange={(e) => setAddName(e.target.value)} />
            <input className="et-modal-input" type="number" placeholder="Amount ₹ *"
              value={addAmount} onChange={(e) => setAddAmount(e.target.value)} min="0.01" />
            <input className="et-modal-input" type="text" placeholder="Note (optional)"
              value={addNote} onChange={(e) => setAddNote(e.target.value)} />
            <DatePickerField value={addDate} onChange={setAddDate} />
            <div className="et-modal-actions">
              <button className="et-modal-cancel" onClick={() => setShowAddModal(false)}>Cancel</button>
              <button className="et-modal-save" onClick={handleAddExpense} disabled={addLoading}>
                {addLoading ? 'Saving…' : 'Save'}
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
};

const TransactionsTab = ({ txns, loading, myUid, expenses = [], expensesLoading, processing, setProcessing }) => {
  const nowMonth = new Date().getMonth();
  const nowYear  = new Date().getFullYear();
  const [selMonth, setSelMonth] = useState(nowMonth);
  const [selYear,  setSelYear]  = useState(nowYear);
  const [activeTab, setActiveTab] = useState('expense'); // 'expense' | 'transactions'

  // Auto-advance to current month when the calendar rolls over
  useEffect(() => {
    const checkMonth = () => {
      const n = new Date();
      setSelMonth(prev => prev !== n.getMonth() ? n.getMonth() : prev);
      setSelYear(prev => prev !== n.getFullYear() ? n.getFullYear() : prev);
    };
    const id = setInterval(checkMonth, 60_000);
    return () => clearInterval(id);
  }, []);

  const filteredTxns = useMemo(() => {
    return txns.filter(txn => {
      const d = txn.createdAt?.toDate?.() || (txn.createdAt ? new Date(txn.createdAt) : null);
      if (!d) return false;
      return d.getMonth() === selMonth && d.getFullYear() === selYear;
    });
  }, [txns, selMonth, selYear]);

  const prevMonth = () => {
    if (selMonth === 0) { setSelMonth(11); setSelYear(y => y - 1); }
    else setSelMonth(m => m - 1);
  };
  const nextMonth = () => {
    if (selMonth === 11) { setSelMonth(0); setSelYear(y => y + 1); }
    else setSelMonth(m => m + 1);
  };
  const isNextDisabled = selMonth === nowMonth && selYear === nowYear;

  const prevYear = () => setSelYear(y => y - 1);
  const nextYear = () => { if (!isNextYearDisabled) setSelYear(y => y + 1); };
  const isNextYearDisabled = selYear >= nowYear;

  return (
    <div className="txns-tab">
      {/* Sticky header: title + date nav + toggle */}
      <div className="txns-sticky-header">
        <div className="tab-header">Expense</div>

        <div className="et-nav-row" style={{ marginBottom: 10 }}>
          <div className="et-nav-pill">
            <button className="et-nav-btn" onPointerDown={prevMonth}>‹</button>
            <span className="et-nav-label">{MONTHS_SHORT[selMonth]}</span>
            <button className="et-nav-btn" onPointerDown={isNextDisabled ? undefined : nextMonth}
              style={{ opacity: isNextDisabled ? 0.3 : 1 }} disabled={isNextDisabled}>›</button>
          </div>
          <div className="et-nav-pill">
            <button className="et-nav-btn" onPointerDown={prevYear}>‹</button>
            <span className="et-nav-label">{selYear}</span>
            <button className="et-nav-btn" onPointerDown={isNextYearDisabled ? undefined : nextYear}
              style={{ opacity: isNextYearDisabled ? 0.3 : 1 }} disabled={isNextYearDisabled}>›</button>
          </div>
        </div>

        {/* Toggle: My Expense | Transactions */}
        <div className="txns-tab-toggle">
          <button
            className={`txns-toggle-btn ${activeTab === 'expense' ? 'active' : ''}`}
            onClick={() => setActiveTab('expense')}
          >My Expense</button>
          <button
            className={`txns-toggle-btn ${activeTab === 'transactions' ? 'active' : ''}`}
            onClick={() => setActiveTab('transactions')}
          >Transactions</button>
        </div>
      </div>

      {/* Scrollable content */}
      <div className="txns-content">
        {activeTab === 'expense' && (
          <ExpenseTracker
            myUid={myUid}
            processing={processing}
            setProcessing={setProcessing}
            selMonth={selMonth}
            setSelMonth={setSelMonth}
            selYear={selYear}
            setSelYear={setSelYear}
          />
        )}

        {activeTab === 'transactions' && (
          <div className="txns-list-wrap">
            {loading && <div className="tab-loading">Loading…</div>}
            {!loading && filteredTxns.length === 0 && (
              <div className="tab-empty">
                <div style={{ fontSize: 48 }}>💳</div>
                <p>No verified transactions yet in {MONTHS[selMonth]} {selYear}.</p>
              </div>
            )}
            <div className="txns-list">
              {filteredTxns.map((txn) => {
                const isSent = txn.senderUid === myUid;
                const date = txn.createdAt?.toDate?.()?.toLocaleDateString('en-IN', {
                  day: 'numeric', month: 'short', year: 'numeric'
                }) || '';
                return (
                  <div key={txn.id} className={`txn-item ${isSent ? 'sent' : 'received'}`}>
                    <div className="txn-icon">{isSent ? '↑' : '↓'}</div>
                    <div className="txn-body">
                      <div className="txn-title">
                        {isSent ? `Paid to ${txn.friendName}` : `Received from ${txn.friendName}`}
                      </div>
                      <div className="txn-text">{txn.text}</div>
                      {date && <div className="txn-date">{date}</div>}
                    </div>
                    <div className={`txn-amount ${isSent ? 'neg' : 'pos'}`}>
                      {isSent ? '-' : '+'}₹{Number(txn.amount || 0).toFixed(2)}
                    </div>
                  </div>
                );
              })}
            </div>
          </div>
        )}
      </div>
    </div>
  );
};

export default TransactionsTab;
