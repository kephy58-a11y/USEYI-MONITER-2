import 'package:flutter/material.dart';
import 'package:hive_ce/hive.dart';

import '../theme/app_colors.dart';
import 'home_screen.dart';

const String kDefaultPin = '1234';

class LockScreen extends StatefulWidget {
  const LockScreen({super.key});
  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  final entered = TextEditingController();
  String? error;
  bool obscure = true;
  Box get _settings => Hive.box('settings');
  String get _storedPin => '${_settings.get('pin', defaultValue: kDefaultPin)}';

  void submit() {
    if (entered.text.trim() == _storedPin) {
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const HomeScreen()));
    } else {
      setState(() => error = 'Incorrect PIN. Please try again.');
      entered.clear();
    }
  }

  @override
  void dispose() { entered.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(children: [
                Container(width: 88, height: 88, padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: AppColors.upshiftBlueSoft, borderRadius: BorderRadius.circular(26)), child: ClipRRect(borderRadius: BorderRadius.circular(18), child: Image.asset('assets/icon/app_icon.png'))),
                const SizedBox(height: 18),
                const Text('Welcome back', style: TextStyle(fontSize: 25, fontWeight: FontWeight.w900, color: AppColors.text)),
                const SizedBox(height: 5),
                const Text('Enter the staff PIN to open USYEI Monitor', textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted)),
                const SizedBox(height: 24),
                Card(child: Padding(padding: const EdgeInsets.all(20), child: Column(children: [
                  TextField(controller: entered, autofocus: true, obscureText: obscure, keyboardType: TextInputType.number, maxLength: 8, textAlign: TextAlign.center, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: 7), decoration: InputDecoration(hintText: '••••', counterText: '', errorText: error, prefixIcon: const Icon(Icons.lock_outline_rounded), suffixIcon: IconButton(onPressed: () => setState(() => obscure = !obscure), icon: Icon(obscure ? Icons.visibility_rounded : Icons.visibility_off_rounded))), onSubmitted: (_) => submit()),
                  const SizedBox(height: 14),
                  FilledButton.icon(onPressed: submit, icon: const Icon(Icons.lock_open_rounded), label: const Text('Unlock')),
                ]))),
                const SizedBox(height: 18),
                const Text('First-time PIN: 1234', style: TextStyle(color: AppColors.muted, fontSize: 12, fontWeight: FontWeight.w600)),
                const SizedBox(height: 5),
                const Text('You can change it from the menu after unlocking.', textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted, fontSize: 11)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
