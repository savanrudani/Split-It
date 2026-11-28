import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user_model.dart';
import 'firestore_service.dart';

class AuthService {
  static final AuthService instance = AuthService._();
  AuthService._();

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn(
    scopes: ['email', 'profile'],
    serverClientId: '1067266274012-ovg3jsidf452u2jn35gupq5g0043tfc6.apps.googleusercontent.com',
  );

  Stream<User?> get authStateChanges => _auth.authStateChanges();
  User? get currentUser => _auth.currentUser;

  UserModel? _cachedUser;
  UserModel? get cachedUser => _cachedUser;

  /// Load cached user profile from persistent storage on startup
  Future<void> loadUserFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final str = prefs.getString('cached_user_profile');
      if (str != null) {
        final decoded = jsonDecode(str) as Map<String, dynamic>;
        _cachedUser = UserModel.fromJsonMap(decoded);
      }
    } catch (_) {}
  }

  void _saveUserToPrefs(UserModel user) {
    unawaited(() async {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('cached_user_profile', jsonEncode(user.toJsonMap()));
      } catch (_) {}
    }());
  }

  bool isSigningIn = false;
  final ValueNotifier<bool> isRestoringSession = ValueNotifier<bool>(false);

  /// Silently restores Firebase Auth from cached Google Sign-In if Android Keystore
  /// failed to persist the Firebase token across cold starts while a local session exists.
  Future<void> trySilentRestore() async {
    if (_auth.currentUser != null || _cachedUser == null) return;
    isRestoringSession.value = true;
    try {
      final googleUser = await _googleSignIn.signInSilently().timeout(const Duration(seconds: 3));
      if (googleUser == null) return;
      final googleAuth = await googleUser.authentication.timeout(const Duration(seconds: 3));
      if (googleAuth.idToken != null && googleAuth.idToken!.isNotEmpty) {
        final credential = GoogleAuthProvider.credential(
          accessToken: googleAuth.accessToken,
          idToken: googleAuth.idToken,
        );
        await _auth.signInWithCredential(credential).timeout(const Duration(seconds: 4));
      }
    } catch (e) {
      debugPrint('[AuthService] Silent restore skipped: $e');
    } finally {
      isRestoringSession.value = false;
    }
  }

  /// Stream of current user's profile document
  Stream<UserModel?> userStream(String uid) {
    return _db.collection('users').doc(uid).snapshots().map((doc) {
      if (!doc.exists) {
        _cachedUser = null;
        return null;
      }
      final model = UserModel.fromFirestore(doc);
      _cachedUser = model;
      _saveUserToPrefs(model);
      // Self-heal: write nameLower if it's missing so name search works
      _healNameLower(uid, doc.data(), model.name);
      return model;
    });
  }

  /// One-time fetch of user profile
  Future<UserModel?> getUser(String uid) async {
    try {
      final doc = await _db.collection('users').doc(uid).get();
      if (!doc.exists) {
        _cachedUser = null;
        return null;
      }
      final model = UserModel.fromFirestore(doc);
      _cachedUser = model;
      _saveUserToPrefs(model);
      // Self-heal: write nameLower if it's missing so name search works
      _healNameLower(uid, doc.data(), model.name);
      return model;
    } catch (_) {
      return _cachedUser;
    }
  }

  /// Silently writes nameLower to the user's own document if the field is absent.
  /// Called whenever the user's own profile is loaded so existing accounts
  /// become searchable by name without requiring a manual migration.
  void _healNameLower(String uid, Map<String, dynamic>? data, String name) {
    if (data == null || data.containsKey('nameLower')) return;
    final lower = name.trim().toLowerCase();
    if (lower.isEmpty) return;
    unawaited(() async {
      try {
        await _db.collection('users').doc(uid).update({'nameLower': lower});
      } catch (_) {}
    }());
  }

  /// Perform Google Sign-In:
  /// Tries native Google Play Services sign-in with serverClientId first.
  /// If native fails (e.g. package name mismatch or missing client), seamlessly falls back
  /// to Firebase Auth Web Provider (Chrome Custom Tabs) which uses the authorized web domain.
  Future<UserCredential?> signInWithGoogle() async {
    isSigningIn = true;
    try {
      // 1. Try native Google Play Services
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      if (googleUser != null) {
        final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
        if (googleAuth.idToken != null && googleAuth.idToken!.isNotEmpty) {
          final OAuthCredential credential = GoogleAuthProvider.credential(
            accessToken: googleAuth.accessToken,
            idToken: googleAuth.idToken,
          );
          return await _auth.signInWithCredential(credential);
        } else {
          debugPrint('GoogleSignIn: idToken is null or empty, falling back to provider...');
        }
      } else {
        // User explicitly cancelled account picker
        isSigningIn = false;
        return null;
      }
    } catch (nativeError) {
      debugPrint('Native GoogleSignIn failed: $nativeError. Falling back to web/provider flow.');
    }

    // 2. Fallback to Firebase Auth Web OAuth Provider (Chrome Custom Tabs)
    try {
      final googleProvider = GoogleAuthProvider();
      googleProvider.addScope('email');
      googleProvider.addScope('profile');
      return await _auth.signInWithProvider(googleProvider);
    } catch (e) {
      isSigningIn = false;
      debugPrint('signInWithProvider error: $e');
      rethrow;
    }
  }

  /// Save profile for first-time Google sign in
  Future<void> saveProfile({
    required String uid,
    required String name,
    required String email,
    required String photo,
    required String phone,
    required String upi,
  }) async {
    final docRef = _db.collection('users').doc(uid);
    final profile = {
      'name': name,
      'nameLower': name.trim().toLowerCase(),
      'email': email,
      'photo': photo,
      'phone': phone,
      'upi': upi,
      'upiIds': [
        {'id': upi, 'label': 'Primary', 'active': true}
      ],
      'createdAt': FieldValue.serverTimestamp(),
    };
    await docRef.set(profile, SetOptions(merge: true));
    _cachedUser = UserModel(
      uid: uid,
      name: name,
      email: email,
      photo: photo,
      phone: phone,
      upi: upi,
      upiIds: [
        UpiEntry(id: upi, label: 'Primary', active: true),
      ],
    );
    isSigningIn = false;
  }

  /// Update user profile (name, phone, upi, etc.)
  Future<void> updateProfile(String uid, Map<String, dynamic> updates) async {
    // Keep nameLower in sync whenever name changes
    if (updates.containsKey('name')) {
      updates['nameLower'] = (updates['name'] as String).trim().toLowerCase();
    }
    await _db.collection('users').doc(uid).update(updates);

    // Propagate profile updates to all friends' subcollections so their lists stay in sync
    unawaited(() async {
      try {
        final friendsSnap = await _db.collection('users').doc(uid).collection('friends').get();
        final batch = _db.batch();
        for (final doc in friendsSnap.docs) {
          final friendUid = doc.id;
          final ref = _db.collection('users').doc(friendUid).collection('friends').doc(uid);
          batch.update(ref, {
            if (updates.containsKey('name')) 'name': updates['name'],
            if (updates.containsKey('phone')) 'phone': updates['phone'],
            if (updates.containsKey('photo')) 'photo': updates['photo'],
            if (updates.containsKey('upi')) 'upi': updates['upi'],
            if (updates.containsKey('upiIds')) 'upiIds': updates['upiIds'],
          });
        }
        await batch.commit();
      } catch (_) {}
    }());
  }

  /// Sign out
  Future<void> signOut() async {
    isSigningIn = false;
    _cachedUser = null;
    FirestoreService.instance.clearCache();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('cached_user_profile');
    } catch (_) {}
    try {
      await _googleSignIn.signOut();
    } catch (_) {}
    await _auth.signOut();
  }
}
