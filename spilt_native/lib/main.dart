import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';
import 'data/models/user_model.dart';
import 'data/services/auth_service.dart';
import 'data/services/avatar_cache_service.dart';
import 'data/services/fcm_service.dart';
import 'data/services/firestore_service.dart';
import 'data/services/unread_service.dart';
import 'presentation/screens/login/login_screen.dart';
import 'presentation/screens/splash/splash_screen.dart';
import 'presentation/navigation/main_shell.dart';

Future<void> _initializeApp() async {
  await Firebase.initializeApp();
  await ThemeController.instance.init();
  await AvatarCacheService.instance.init();
  await AuthService.instance.loadUserFromPrefs();
  await AuthService.instance.trySilentRestore();
  await UnreadService.instance.loadFromPrefs();
  await FirestoreService.instance.loadLedgerFromPrefs();
  await FirestoreService.instance.loadFriendsFromPrefs();
  await FirestoreService.instance.loadSplitFrequenciesFromPrefs();
  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  await FCMService.instance.init();
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  // Log Flutter framework errors to console and logcat
  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.presentError(details);
    debugPrint('FLUTTER_FRAMEWORK_ERROR: ${details.exceptionAsString()}\n${details.stack}');
  };

  // Safe error widget instead of blank gray screen
  ErrorWidget.builder = (FlutterErrorDetails details) {
    debugPrint('FLUTTER_ERROR_WIDGET: ${details.exceptionAsString()}\n${details.stack}');
    return Material(
      color: Colors.transparent,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Text(
            'Render error:\n${details.exceptionAsString()}',
            style: const TextStyle(color: Colors.red, fontSize: 11),
          ),
        ),
      ),
    );
  };

  // Lock orientation strictly to portrait mode
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]);

  // Edge-to-edge layout so gradients flow behind camera cutout notch smoothly
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    statusBarBrightness: Brightness.dark,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarDividerColor: Colors.transparent,
  ));

  // Launch initialization concurrently with frame 0 rendering
  final initFuture = _initializeApp();

  runApp(SplitItApp(initFuture: initFuture));
}

class SplitItApp extends StatelessWidget {
  final Future<void> initFuture;

  const SplitItApp({super.key, required this.initFuture});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ThemeController.instance,
      builder: (context, _) {
        return MaterialApp(
          title: 'Split It',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: ThemeController.instance.isDark ? ThemeMode.dark : ThemeMode.light,
          themeAnimationDuration: Duration.zero,
          home: SplashScreen(initFuture: initFuture),
        );
      },
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: AuthService.instance.authStateChanges,
      initialData: FirebaseAuth.instance.currentUser,
      builder: (context, authSnapshot) {
        final firebaseUser = authSnapshot.data;
        if (firebaseUser == null) {
          return ValueListenableBuilder<bool>(
            valueListenable: AuthService.instance.isRestoringSession,
            builder: (context, isRestoring, _) {
              if (isRestoring ||
                  (authSnapshot.connectionState == ConnectionState.waiting &&
                      FirebaseAuth.instance.currentUser == null)) {
                return const Scaffold(
                  backgroundColor: AppColors.bgDark,
                  body: Center(
                    child: SizedBox(
                      width: 28,
                      height: 28,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: AppColors.brandRed,
                      ),
                    ),
                  ),
                );
              }
              return LoginScreen(
                key: const ValueKey('login_screen'),
                onLoginSuccess: () {},
              );
            },
          );
        }

        // Listen to Firestore profile
        return StreamBuilder<UserModel?>(
          stream: AuthService.instance.userStream(firebaseUser.uid),
          initialData: AuthService.instance.cachedUser?.uid == firebaseUser.uid
              ? AuthService.instance.cachedUser
              : null,
          builder: (context, userSnapshot) {
            final user = userSnapshot.data;
            if (user != null && user.phone.isNotEmpty) {
              AuthService.instance.isSigningIn = false;

              // Register FCM token
              FCMService.instance.registerToken(user.uid);

              return MainShell(
                key: const PageStorageKey('main_shell'),
                user: user,
                onLogout: () async {
                  FCMService.instance.deleteToken(user.uid).catchError((_) {});
                  await AuthService.instance.signOut();
                },
              );
            }

            // While waiting for profile stream from Firestore
            if (userSnapshot.connectionState == ConnectionState.waiting && user == null) {
              // If user is actively signing in on LoginScreen, preserve LoginScreen in its
              // loading state ("Connecting to Google…") WITHOUT passing initialFirebaseUser,
              // so it does NOT prematurely flash the "Complete Your Profile" card!
              if (AuthService.instance.isSigningIn) {
                return LoginScreen(
                  key: const ValueKey('login_screen'),
                  onLoginSuccess: () {},
                );
              }

              // On cold start for an authenticated user waiting for profile stream
              return const Scaffold(
                backgroundColor: AppColors.bgDark,
                body: Center(
                  child: SizedBox(
                    width: 28,
                    height: 28,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: AppColors.brandRed,
                    ),
                  ),
                ),
              );
            }

            // Once Firestore has confirmed the user document does not exist or has empty phone,
            // this is an actual new user who needs to complete their profile.
            return LoginScreen(
              key: const ValueKey('login_screen'),
              onLoginSuccess: () {},
              initialFirebaseUser: firebaseUser,
            );
          },
        );
      },
    );
  }
}
