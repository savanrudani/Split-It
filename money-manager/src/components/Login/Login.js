import React, { useState } from 'react';
import './Login.css';

const Login = ({ loginWithGoogle, saveProfile, authError, needsProfile, user, logout }) => {
  const [phone, setPhone] = useState('');
  const [upi, setUpi] = useState('');
  const [loading, setLoading] = useState(false);
  const [localError, setLocalError] = useState('');
  const [switchingAccount, setSwitchingAccount] = useState(false);

  const error = localError || authError;

  const handleGoogle = async () => {
    if (loading) return; // strict guard against double-click
    setLocalError('');
    setLoading(true);
    try {
      await loginWithGoogle();
    } finally {
      setLoading(false);
    }
  };

  const handleSaveProfile = async () => {
    if (loading) return; // strict guard against double-click
    setLocalError('');
    if (!phone.trim()) { setLocalError('Enter your phone number.'); return; }
    if (!upi.trim()) { setLocalError('Enter your UPI ID.'); return; }
    if (!/^\d{10}$/.test(phone.replace(/\D/g, ''))) {
      setLocalError('Enter a valid 10-digit phone number.'); return;
    }
    setLoading(true);
    try {
      await saveProfile({ phone: phone.trim(), upi: upi.trim() });
    } finally {
      setLoading(false);
    }
  };

  const handleSwitchAccount = async () => {
    if (switchingAccount) return;
    setSwitchingAccount(true);
    try {
      // Sign out the current Firebase user so Google account picker shows again
      if (logout) await logout();
    } finally {
      setSwitchingAccount(false);
    }
  };

  // ── Screen 2: Complete profile ───────────────────────────────────────────
  if (needsProfile && user) {
    return (
      <div className="login-container">
        <div className="login-card">
          <div className="login-logo">
            <img src={process.env.PUBLIC_URL + '/app_icon.png'} alt="SpiltPay" className="logo-img" />
            <span className="logo-icon logo-icon-fallback" style={{ display: 'none' }}>₹</span>
          </div>
          <h1 className="login-title">One more step</h1>
          <p className="login-subtitle">Add your payment details</p>
          <div className="google-user-preview">
            {user.photo
              ? <img src={user.photo} alt={user.name} className="google-user-photo" referrerPolicy="no-referrer" />
              : <div className="google-user-avatar">{user.name?.charAt(0)}</div>}
            <div style={{ flex: 1 }}>
              <div className="google-user-name">{user.name}</div>
              <div className="google-user-email">{user.email}</div>
            </div>
            {/* Switch Account — lets user go back and pick a different Google account */}
            <button
              className="switch-account-btn"
              onClick={handleSwitchAccount}
              disabled={switchingAccount || loading}
              title="Use a different Google account"
            >
              {switchingAccount ? '…' : '↩ Switch'}
            </button>
          </div>
          <div className="login-form">
            <div className="input-group">
              <label>Phone Number</label>
              <input
                type="tel"
                placeholder="10-digit mobile number"
                value={phone}
                disabled={loading}
                onChange={(e) => setPhone(e.target.value.replace(/\D/g, '').slice(0, 10))}
              />
            </div>
            <div className="input-group">
              <label>UPI ID</label>
              <input
                type="text"
                placeholder="name@upi or name@okaxis"
                value={upi}
                disabled={loading}
                onChange={(e) => setUpi(e.target.value)}
                onKeyDown={(e) => e.key === 'Enter' && handleSaveProfile()}
              />
              <div className="upi-info-box">
                Enter the UPI ID where you want to receive money
              </div>
            </div>
            {error && <div className="login-error">{error}</div>}
            <button className="login-btn" onClick={handleSaveProfile} disabled={loading}>
              {loading
                ? <span className="btn-spinner-row"><span className="btn-spinner" />Saving…</span>
                : 'Get Started'}
            </button>
          </div>
        </div>
      </div>
    );
  }

  // ── Screen 1: Sign in ────────────────────────────────────────────────────
  return (
    <div className="login-container">
      <div className="login-card">
        <div className="login-logo">
          <img src={process.env.PUBLIC_URL + '/app_icon.png'} alt="SpiltPay" className="logo-img" />
          <span className="logo-icon logo-icon-fallback" style={{ display: 'none' }}>₹</span>
        </div>
        <h1 className="login-title">SpiltPay</h1>
        <p className="login-subtitle">Split expenses, settle instantly</p>

        <div className="features-list">
          <div className="feature-item"><span>🧾</span><span>Track shared expenses</span></div>
          <div className="feature-item"><span>💸</span><span>Split bills equally or custom</span></div>
          <div className="feature-item"><span>📲</span><span>Pay via Google Pay / UPI</span></div>
        </div>

        {error && <div className="login-error">{error}</div>}

        <button className="google-btn" onClick={handleGoogle} disabled={loading}>
          {loading
            ? <span className="btn-spinner-row"><span className="btn-spinner-dark" />Signing in…</span>
            : <><GoogleIcon /><span>Continue with Google</span></>}
        </button>

        <p className="login-terms">By continuing, you agree to our Terms of Service.</p>
      </div>
    </div>
  );
};

const GoogleIcon = () => (
  <svg width="20" height="20" viewBox="0 0 48 48" style={{ flexShrink: 0 }}>
    <path fill="#EA4335" d="M24 9.5c3.54 0 6.71 1.22 9.21 3.6l6.85-6.85C35.9 2.38 30.47 0 24 0 14.62 0 6.51 5.38 2.56 13.22l7.98 6.19C12.43 13.72 17.74 9.5 24 9.5z" />
    <path fill="#4285F4" d="M46.98 24.55c0-1.57-.15-3.09-.38-4.55H24v9.02h12.94c-.58 2.96-2.26 5.48-4.78 7.18l7.73 6c4.51-4.18 7.09-10.36 7.09-17.65z" />
    <path fill="#FBBC05" d="M10.53 28.59c-.48-1.45-.76-2.99-.76-4.59s.27-3.14.76-4.59l-7.98-6.19C.92 16.46 0 20.12 0 24c0 3.88.92 7.54 2.56 10.78l7.97-6.19z" />
    <path fill="#34A853" d="M24 48c6.48 0 11.93-2.13 15.89-5.81l-7.73-6c-2.15 1.45-4.92 2.3-8.16 2.3-6.26 0-11.57-4.22-13.47-9.91l-7.98 6.19C6.51 42.62 14.62 48 24 48z" />
  </svg>
);

export default Login;
