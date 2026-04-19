import { useState, useEffect } from 'react';
import {
  GoogleAuthProvider,
  signInWithPopup,
  signInWithCredential,
  createUserWithEmailAndPassword,
  signInWithEmailAndPassword,
  updateProfile as firebaseUpdateProfile,
  signOut,
  onAuthStateChanged,
} from 'firebase/auth';
import { doc, setDoc, getDoc, getDocFromCache, updateDoc, serverTimestamp } from 'firebase/firestore';
import { auth, db } from '../firebase';
import { deleteFCMToken } from './useFCM';

const googleProvider = new GoogleAuthProvider();

// Check at call-time, not module load time — Android bridge is injected after page load
const isWebView = () =>
  typeof window.Android !== 'undefined' ||
  navigator.userAgent.includes('wv') ||
  (navigator.userAgent.includes('Android') && navigator.userAgent.includes('Version/'));

const useAuth = () => {
  const [user, setUser] = useState(undefined);
  const [authError, setAuthError] = useState('');
  const [needsProfile, setNeedsProfile] = useState(false);

  useEffect(() => {
    window.onGoogleSignInResult = async (response) => {
      if (!response || response === 'CANCELLED') return;
      if (response.startsWith('ERROR')) {
        const errDetail = response.replace('ERROR:', '');
        console.error('Google sign-in error from Flutter:', errDetail);
        setAuthError('Google sign-in failed: ' + errDetail);
        return;
      }
      if (response.startsWith('SUCCESS|')) {
        const parts = response.split('|');
        const idToken = parts[1];
        const accessToken = parts[2] || null;
        try {
          const credential = GoogleAuthProvider.credential(idToken, accessToken);
          await signInWithCredential(auth, credential);
        } catch (err) {
          console.error('signInWithCredential error:', err);
          setAuthError(friendlyError(err.code));
        }
      }
    };

    const unsub = onAuthStateChanged(auth, async (firebaseUser) => {
      if (firebaseUser) {
        // Try cache first — works instantly offline, falls back to network
        let snap = null;
        try {
          snap = await getDocFromCache(doc(db, 'users', firebaseUser.uid));
        } catch (_) {
          // Not in cache yet — fetch from network
          try { snap = await getDoc(doc(db, 'users', firebaseUser.uid)); } catch (_) {}
        }
        if (snap && snap.exists()) {
          const userData = { uid: firebaseUser.uid, ...snap.data() };
          // Cache for instant render on next open
          try { localStorage.setItem('cachedUser', JSON.stringify(userData)); } catch (_) {}
          setUser(userData);
          setNeedsProfile(false);
        } else {
          setUser({
            uid: firebaseUser.uid,
            name: firebaseUser.displayName || '',
            email: firebaseUser.email || '',
            photo: firebaseUser.photoURL || '',
          });
          setNeedsProfile(true);
        }
      } else {
        setUser(null);
        setNeedsProfile(false);
      }
    });
    return unsub;
  }, []);

  const loginWithGoogle = () => {
    setAuthError('');
    // In Flutter WebView: postMessage to native and return a Promise that
    // resolves ONLY when onGoogleSignInResult fires — keeps the loading
    // spinner alive until Firebase auth actually completes.
    if (typeof window.Android !== 'undefined') {
      return new Promise((resolve) => {
        // Wrap the existing callback so we can resolve our promise
        const originalCallback = window.onGoogleSignInResult;
        window.onGoogleSignInResult = async (response) => {
          // Restore original (the useEffect sets it) then call it
          window.onGoogleSignInResult = originalCallback;
          if (originalCallback) await originalCallback(response);
          resolve();
        };
        window.Android.postMessage('googleSignIn');
      });
    }
    // Fallback: user-agent based WebView detection (bridge not ready yet)
    if (isWebView()) {
      return new Promise((resolve) => {
        setTimeout(() => {
          if (typeof window.Android !== 'undefined') {
            const originalCallback = window.onGoogleSignInResult;
            window.onGoogleSignInResult = async (response) => {
              window.onGoogleSignInResult = originalCallback;
              if (originalCallback) await originalCallback(response);
              resolve();
            };
            window.Android.postMessage('googleSignIn');
          } else {
            setAuthError('Flutter bridge not ready. Please restart the app.');
            resolve();
          }
        }, 500);
      });
    }
    // Browser: use popup
    return signInWithPopup(auth, googleProvider).catch((err) => {
      console.error('Google sign-in error:', err.code, err.message);
      setAuthError(friendlyError(err.code));
    });
  };

  const loginWithEmail = async (email, password) => {
    setAuthError('');
    try {
      await signInWithEmailAndPassword(auth, email, password);
    } catch (err) {
      console.error('Email sign-in error:', err.code);
      setAuthError(friendlyError(err.code));
    }
  };

  const registerWithEmail = async (name, email, password) => {
    setAuthError('');
    try {
      const cred = await createUserWithEmailAndPassword(auth, email, password);
      await firebaseUpdateProfile(cred.user, { displayName: name });
      setNeedsProfile(true);
    } catch (err) {
      console.error('Register error:', err.code);
      setAuthError(friendlyError(err.code));
    }
  };

  // Called once after Google sign-in for new users
  const saveProfile = async ({ phone, upi }) => {
    setAuthError('');
    try {
      const firebaseUser = auth.currentUser;
      const profile = {
        name: firebaseUser.displayName || user.name,
        email: firebaseUser.email || user.email,
        photo: firebaseUser.photoURL || '',
        phone,
        // upiIds: array of { id, label, active }
        upiIds: [{ id: upi, label: 'Primary', active: true }],
        upi, // active UPI shortcut
        createdAt: serverTimestamp(),
      };
      await setDoc(doc(db, 'users', firebaseUser.uid), profile);
      setUser({ uid: firebaseUser.uid, ...profile });
      setNeedsProfile(false);
    } catch (err) {
      console.error('Save profile error:', err);
      setAuthError('Failed to save profile. Try again.');
    }
  };

  // Edit name and/or UPI list from profile screen
  const updateProfile = async (updates) => {
    try {
      const ref = doc(db, 'users', auth.currentUser.uid);
      await updateDoc(ref, updates);
      setUser((prev) => ({ ...prev, ...updates }));
    } catch (err) {
      console.error('Update profile error:', err);
    }
  };

  const logout = async () => {
    if (auth.currentUser) {
      await deleteFCMToken(auth.currentUser.uid);
    }
    try { localStorage.removeItem('cachedUser'); } catch (_) {}
    return signOut(auth);
  };

  return { user, authError, needsProfile, loginWithGoogle, loginWithEmail, registerWithEmail, saveProfile, updateProfile, logout };
};

const friendlyError = (code) => {
  switch (code) {
    case 'auth/popup-closed-by-user':     return 'Sign-in cancelled.';
    case 'auth/network-request-failed':   return 'Network error. Check your connection.';
    case 'auth/too-many-requests':        return 'Too many attempts. Please wait.';
    case 'auth/popup-blocked':            return 'Popup blocked. Allow popups for this site.';
    case 'auth/user-not-found':           return 'No account found with this email.';
    case 'auth/wrong-password':           return 'Incorrect password.';
    case 'auth/email-already-in-use':     return 'Email already registered. Sign in instead.';
    case 'auth/weak-password':            return 'Password must be at least 6 characters.';
    case 'auth/invalid-email':            return 'Invalid email address.';
    case 'auth/invalid-credential':       return 'Incorrect email or password.';
    default:                              return `Error (${code}). Check browser console.`;
  }
};

export default useAuth;
