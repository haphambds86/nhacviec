import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'alarm_service.dart';
import 'catalog.dart';
import 'firebase_options.dart';
import 'ring_wait.dart';
import 'shell.dart';
import 'login_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Firebase khoi dong song song de man hinh chuong len nhanh nhat co the.
  final firebase = Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  final pending = await AlarmService.pendingRing(); // vua den gio chuong?
  runApp(NhacViecApp(firebase: firebase, pendingRing: pending));
  // Khoi tao chuong sau khi giao dien da len de mo app nhanh hon.
  try {
    await AlarmService.init();
  } catch (e) {
    debugPrint('Khoi tao bao thuc loi: $e');
  }
}

ThemeData _theme(Brightness b) {
  final light = b == Brightness.light;
  final cs = ColorScheme.fromSeed(seedColor: kPurple, brightness: b);
  return ThemeData(
    useMaterial3: true,
    colorScheme: cs,
    scaffoldBackgroundColor: light ? const Color(0xFFF7F6FC) : null,
    appBarTheme: AppBarTheme(
      backgroundColor: light ? kPurple : cs.surfaceContainer,
      foregroundColor: light ? Colors.white : cs.onSurface,
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: kPurple,
      foregroundColor: Colors.white,
    ),
    inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
  );
}

class NhacViecApp extends StatelessWidget {
  final Future<FirebaseApp> firebase;
  final Map<String, dynamic>? pendingRing;
  const NhacViecApp({super.key, required this.firebase, this.pendingRing});

  Widget _gate() => FutureBuilder<FirebaseApp>(
        future: firebase,
        builder: (context, fb) {
          if (fb.hasError) {
            return Scaffold(body: Center(child: Text('Không kết nối được Firebase: ${fb.error}')));
          }
          if (!fb.hasData) {
            return const Scaffold(body: Center(child: CircularProgressIndicator()));
          }
          return StreamBuilder<User?>(
            stream: FirebaseAuth.instance.authStateChanges(),
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) {
                return const Scaffold(body: Center(child: CircularProgressIndicator()));
              }
              final user = snap.data;
              return user == null ? const LoginScreen() : AppShell(user: user);
            },
          );
        },
      );

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Nhắc việc',
      debugShowCheckedModeBanner: false,
      navigatorKey: AlarmService.navKey,
      locale: const Locale('vi'),
      supportedLocales: const [Locale('vi')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      themeMode: ThemeMode.system,
      home: pendingRing != null ? RingWait(info: pendingRing!, next: _gate()) : _gate(),
    );
  }
}
