import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';

import 'screens/splash_screen.dart';
import 'theme/app_colors.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Firebase is optional at startup: if it cannot initialise (for example no
  // google-services.json in a local build), the app still runs fully offline.
  try {
    await Firebase.initializeApp();
  } catch (e) {
    debugPrint('Firebase not available: $e');
  }
  await Hive.initFlutter();
  await Hive.openBox('students');
  await Hive.openBox('attendance');
  await Hive.openBox('settings');
  await Hive.openBox('programs');
  await Hive.openBox('activities');
  await Hive.openBox('sync_meta');
  runApp(const UseyiMonitorApp());
}

class UseyiMonitorApp extends StatelessWidget {
  const UseyiMonitorApp({super.key});

  ThemeData _buildTheme(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final blue = dark ? AppColors.blueOnDark : AppColors.blueOnLight;
    final surface = dark ? const Color(0xFF172235) : Colors.white;
    final background = dark ? const Color(0xFF0B1422) : AppColors.background;
    final foreground = dark ? const Color(0xFFF3F6FC) : AppColors.text;
    final muted = dark ? const Color(0xFFB6C2D2) : const Color(0xFF667085);
    final borderColor = dark ? const Color(0xFF2B3B52) : const Color(0xFFE2E7F0);
    final scheme = ColorScheme.fromSeed(seedColor: blue, brightness: brightness).copyWith(
      primary: blue, onPrimary: Colors.white,
      secondary: AppColors.upshiftOrange, onSecondary: Colors.white,
      surface: surface, onSurface: foreground, onSurfaceVariant: muted,
    );
    final border = OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: borderColor));
    return ThemeData(
      useMaterial3: true, brightness: brightness, colorScheme: scheme,
      scaffoldBackgroundColor: background, fontFamily: 'sans',
      appBarTheme: AppBarTheme(backgroundColor: surface, foregroundColor: foreground, elevation: 0, scrolledUnderElevation: 0, centerTitle: false),
      cardTheme: CardThemeData(color: surface, elevation: 0, surfaceTintColor: Colors.transparent, margin: EdgeInsets.zero, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: borderColor))),
      drawerTheme: DrawerThemeData(backgroundColor: surface),
      dividerColor: borderColor,
      textTheme: ThemeData(brightness: brightness).textTheme.apply(bodyColor: foreground, displayColor: foreground),
      inputDecorationTheme: InputDecorationTheme(filled: true, fillColor: surface, border: border, enabledBorder: border, focusedBorder: border.copyWith(borderSide: BorderSide(color: blue, width: 2)), contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16)),
      filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52), backgroundColor: blue, foregroundColor: Colors.white, textStyle: const TextStyle(fontWeight: FontWeight.w800), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)))),
      outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50), foregroundColor: blue, side: BorderSide(color: blue), textStyle: const TextStyle(fontWeight: FontWeight.w700), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)))),
      navigationBarTheme: NavigationBarThemeData(backgroundColor: surface, indicatorColor: dark ? const Color(0xFF203C5D) : const Color(0xFFEAF3FF), labelBehavior: NavigationDestinationLabelBehavior.alwaysShow),
      floatingActionButtonTheme: FloatingActionButtonThemeData(backgroundColor: blue, foregroundColor: Colors.white, elevation: 5),
      popupMenuTheme: PopupMenuThemeData(color: surface),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = Hive.box('settings');
    return ValueListenableBuilder(
      valueListenable: settings.listenable(keys: const ['darkMode']),
      builder: (context, box, _) {
        final darkMode = box.get('darkMode', defaultValue: false) == true;
        AppColors.isDark = darkMode; // must be set before any screen builds
        return MaterialApp(
          title: 'USYEI Monitor', debugShowCheckedModeBanner: false,
          theme: _buildTheme(Brightness.light),
          darkTheme: _buildTheme(Brightness.dark),
          themeMode: darkMode ? ThemeMode.dark : ThemeMode.light,
          home: const SplashScreen(),
          builder: (context, child) {
            // Keep layouts intact when a phone uses a very large or tiny system font.
            final media = MediaQuery.of(context);
            return MediaQuery(
              data: media.copyWith(textScaler: media.textScaler.clamp(minScaleFactor: 0.85, maxScaleFactor: 1.2)),
              child: child ?? const SizedBox.shrink(),
            );
          },
        );
      },
    );
  }
}
