import 'package:flutter/material.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:hive_ce/hive.dart';

import 'screens/splash_screen.dart';
import 'theme/app_colors.dart';
import 'theme/theme_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Hive.initFlutter();
  await Hive.openBox('students');
  await Hive.openBox('attendance');
  await Hive.openBox('settings');
  AppThemeController.dark.value = Hive.box('settings').get('darkMode', defaultValue: false) == true;
  runApp(const UseyiMonitorApp());
}

class UseyiMonitorApp extends StatelessWidget {
  const UseyiMonitorApp({super.key});

  @override
  Widget build(BuildContext context) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: const BorderSide(color: AppColors.border),
    );

    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.upshiftBlue,
      brightness: Brightness.light,
    ).copyWith(
      primary: AppColors.upshiftBlue,
      onPrimary: Colors.white,
      secondary: AppColors.upshiftOrange,
      onSecondary: Colors.white,
      surface: AppColors.surface,
    );

    final darkScheme = ColorScheme.fromSeed(seedColor: AppColors.upshiftBlue, brightness: Brightness.dark).copyWith(primary: AppColors.upshiftBlue, secondary: AppColors.upshiftOrange);
    return ValueListenableBuilder<bool>(valueListenable: AppThemeController.dark, builder: (context, darkMode, _) => MaterialApp(
      title: 'USYEI Monitor',
      debugShowCheckedModeBanner: false,
      themeMode: darkMode ? ThemeMode.dark : ThemeMode.light,
      darkTheme: ThemeData(useMaterial3: true, colorScheme: darkScheme, scaffoldBackgroundColor: const Color(0xFF101820), appBarTheme: const AppBarTheme(backgroundColor: Color(0xFF172532), foregroundColor: Colors.white), cardTheme: CardThemeData(color: const Color(0xFF1B2A36), elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))), floatingActionButtonTheme: const FloatingActionButtonThemeData(backgroundColor: AppColors.upshiftOrange, foregroundColor: Colors.white)),
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: scheme,
        scaffoldBackgroundColor: AppColors.background,
        fontFamily: 'sans',
        appBarTheme: const AppBarTheme(
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.text,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: false,
        ),
        cardTheme: CardThemeData(
          color: AppColors.surface,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: AppColors.border),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            backgroundColor: AppColors.upshiftBlue,
            foregroundColor: Colors.white,
            textStyle: const TextStyle(fontWeight: FontWeight.w800),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(50),
            foregroundColor: AppColors.upshiftBlue,
            side: const BorderSide(color: AppColors.upshiftBlue),
            textStyle: const TextStyle(fontWeight: FontWeight.w700),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: AppColors.surface,
          border: border,
          enabledBorder: border,
          focusedBorder: border.copyWith(
            borderSide: const BorderSide(color: AppColors.upshiftBlue, width: 2),
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        ),
        navigationBarTheme: NavigationBarThemeData(
          height: 72,
          backgroundColor: Colors.white,
          indicatorColor: AppColors.upshiftBlueSoft,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          labelTextStyle: WidgetStateProperty.resolveWith((states) {
            final selected = states.contains(WidgetState.selected);
            return TextStyle(
              fontSize: 11,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
              color: selected ? AppColors.upshiftBlue : AppColors.muted,
            );
          }),
          iconTheme: WidgetStateProperty.resolveWith((states) {
            final selected = states.contains(WidgetState.selected);
            return IconThemeData(
              size: 23,
              color: selected ? AppColors.upshiftBlue : AppColors.muted,
            );
          }),
        ),
        floatingActionButtonTheme: const FloatingActionButtonThemeData(
          backgroundColor: AppColors.upshiftBlue,
          foregroundColor: Colors.white,
          elevation: 5,
        ),
      ),
      home: const SplashScreen(),
    ));
  }
}
