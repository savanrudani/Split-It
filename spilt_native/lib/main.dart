import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';
import 'data/models/user_model.dart';
import 'data/services/auth_service.dart';
import 'data/services/fcm_service.dart';
import 'presentation/screens/login/login_screen.dart';
import 'presentation/screens/splash/splash_screen.dart';
import 'presentation/navigation/main_shell.dart';

Future<void> _initializeApp() async {
  await Firebase.initializeApp();
  await ThemeController.instance.init();
  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  await FCMService.instance.init();
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();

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
          if (authSnapshot.connectionState == ConnectionState.waiting &&
              FirebaseAuth.instance.currentUser == null) {
            return const Scaffold(
              backgroundColor: AppColors.bgDark,
              body: SizedBox(),
            );
          }
          return LoginScreen(
            key: const ValueKey('login_screen'),
            onLoginSuccess: () {},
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
                user: user,
                onLogout: () async {
                  FCMService.instance.deleteToken(user.uid).catchError((_) {});
                  await AuthService.instance.signOut();
                },
              );
            }

            // On cold start for an authenticated user waiting for profile stream
            if (userSnapshot.connectionState == ConnectionState.waiting &&
                user == null &&
                AuthService.instance.cachedUser?.uid != firebaseUser.uid &&
                !AuthService.instance.isSigningIn) {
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
              initialFirebaseUser: firebaseUser,
            );
          },
        );
      },
    );
  }
}
