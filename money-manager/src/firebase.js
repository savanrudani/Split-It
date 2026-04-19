import { initializeApp } from 'firebase/app';
import { initializeAuth, indexedDBLocalPersistence } from 'firebase/auth';
import { initializeFirestore, CACHE_SIZE_UNLIMITED, persistentLocalCache, persistentSingleTabManager } from 'firebase/firestore';

const firebaseConfig = {
  apiKey: "AIzaSyCIg0UommOt7Lp_gkqN9gJdyDpPXvshi-0",
  authDomain: "spiltapp-b3f9c.firebaseapp.com",
  projectId: "spiltapp-b3f9c",
  storageBucket: "spiltapp-b3f9c.firebasestorage.app",
  messagingSenderId: "1067266274012",
  appId: "1:1067266274012:web:9a7e3bcdd5b33464dc7a19",
  measurementId: "G-27RMY7C5J3",
};

export const isFirebaseConfigured = true;

const app = initializeApp(firebaseConfig);

// Use IndexedDB for auth persistence — survives WebView restarts without network
export const auth = initializeAuth(app, {
  persistence: indexedDBLocalPersistence,
});

// Single-tab persistent cache — works fully offline in WebView (no tab coordination needed)
export const db = initializeFirestore(app, {
  localCache: persistentLocalCache({
    cacheSizeBytes: CACHE_SIZE_UNLIMITED,
    tabManager: persistentSingleTabManager({ forceOwnership: true }),
  }),
});

export default app;
