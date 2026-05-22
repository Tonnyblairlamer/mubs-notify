import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'firebase_options.dart';
import 'services/auth_service.dart';
import 'services/messaging_service.dart';
import 'screens/splash_screen.dart';
import 'screens/login_screen.dart';
import 'screens/admin_dashboard.dart';
import 'screens/student_home.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (_) {
    // Already initialized — safe to ignore on hot restart
  }

  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final _auth = AuthService();
  final _messaging = MessagingService();
  final _navigatorKey = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    _messaging.onNotificationTap = (noticeId) {
      _navigatorKey.currentState?.pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const StudentHome()),
        (route) => false,
      );
    };
    _messaging.init().then((_) => _messaging.subscribeDefaultTopics());
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<AuthService>.value(value: _auth),
        Provider<MessagingService>.value(value: _messaging),
      ],
      child: MaterialApp(
        navigatorKey: _navigatorKey,
        title: 'MUBS Noticeboard',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2D6A4F)),
          useMaterial3: true,
        ),
        home: const _AppRouter(),
      ),
    );
  }
}

/// Handles splash → auth check → correct screen routing.
class _AppRouter extends StatefulWidget {
  const _AppRouter();

  @override
  State<_AppRouter> createState() => _AppRouterState();
}

class _AppRouterState extends State<_AppRouter> {
  bool _splashDone = false;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _splashDone = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_splashDone) return const SplashScreen();

    final auth = context.read<AuthService>();

    return StreamBuilder(
      stream: auth.authState,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SplashScreen();
        }

        // Not logged in
        if (snapshot.data == null) {
          return const LoginScreen();
        }

        // Logged in — fetch role with a timeout so it never hangs
        return FutureBuilder<String?>(
          future: auth
              .getUserRole(auth.currentUser!.uid)
              .timeout(const Duration(seconds: 5), onTimeout: () => 'Student'),
          builder: (context, snap) {
            if (snap.connectionState == ConnectionState.waiting) {
              return const SplashScreen();
            }
            final role = snap.data ?? 'Student';
            if (role == 'Admin') return const AdminDashboard();
            return const StudentHome();
          },
        );
      },
    );
  }
}
