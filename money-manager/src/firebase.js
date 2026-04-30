import { initializeApp } from 'firebase/app';
import { initializeAuth, indexedDBLocalPersistence } from 'firebase/auth';
import { initializeFirestore, memoryLocalCache } from 'firebase/firestore';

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

// Memory cache eliminates the 5-second IndexedDB tab manager lock delay in WebViews
export const db = initializeFirestore(app, {
  localCache: memoryLocalCache(),
});

export default app;
