import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../services/cloud_sync.dart';
import '../theme/app_colors.dart';
import 'lock_screen.dart';

/// True when Firebase started correctly (needs google-services.json in the build).
bool get firebaseReady => Firebase.apps.isNotEmpty;

/// Turns Firebase error codes into plain-language messages.
String authErrorMessage(FirebaseAuthException e) {
  switch (e.code) {
    case 'invalid-email':
      return 'That email address does not look right.';
    case 'user-not-found':
    case 'wrong-password':
    case 'invalid-credential':
      return 'Incorrect email or password.';
    case 'email-already-in-use':
      return 'An account with this email already exists. Try signing in instead.';
    case 'weak-password':
      return 'Password is too weak. Use at least 6 characters.';
    case 'user-disabled':
      return 'This account has been disabled. Contact your administrator.';
    case 'too-many-requests':
      return 'Too many attempts. Please wait a few minutes and try again.';
    case 'network-request-failed':
      return 'No internet connection. Connect to the internet and try again.';
    case 'operation-not-allowed':
      return 'Email/password sign-in is not switched on in Firebase yet. '
          'Open Firebase console > Authentication > Sign-in method > Email/Password > Enable.';
    case 'internal-error':
    case 'unknown':
      return 'Firebase reported a problem (${e.code}): ${e.message ?? 'no details'}. '
          'Check your internet connection and try again.';
    default:
      return 'Could not complete that (${e.code}): ${e.message ?? 'no details'}';
  }
}

DateTime? _lastVerificationSent;
bool _sendingVerification = false;

/// Sends (or re-sends) the verification email. Returns an error message,
/// or null when the email was handed to Firebase successfully.
Future<String?> sendVerificationEmail() async {
  final user = FirebaseAuth.instance.currentUser;
  if (user == null) return 'You are signed out. Please sign in again.';
  _sendingVerification = true;
  try {
    await user.sendEmailVerification();
    _lastVerificationSent = DateTime.now();
    return null;
  } on FirebaseAuthException catch (e) {
    return authErrorMessage(e);
  } catch (_) {
    return 'Could not send the email. Check your internet connection.';
  } finally {
    _sendingVerification = false;
  }
}

/// Signs out and returns to the login flow.
Future<void> signOutAndRestart(BuildContext context) async {
  final nav = Navigator.of(context);
  CloudSync.stop();
  if (firebaseReady) {
    try {
      await FirebaseAuth.instance.signOut();
    } catch (_) {}
  }
  nav.pushAndRemoveUntil(
    MaterialPageRoute(builder: (_) => const AuthGate()),
    (route) => false,
  );
}

/// Decides what to show after the splash screen:
/// not signed in -> login, signed in -> staff PIN screen. If Firebase is
/// unavailable the app still works locally and goes straight to the PIN screen.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    if (!firebaseReady) return const LockScreen();
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.userChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        final user = snapshot.data;
        if (user == null) return const LoginScreen();
        // Verification is a hard prerequisite. Approval is checked separately
        // by CloudSync and, critically, by Firestore Security Rules.
        if (!user.emailVerified) return const VerifyEmailScreen();
        return const LockScreen();
      },
    );
  }
}

class _AuthLogo extends StatelessWidget {
  const _AuthLogo();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 88,
      height: 88,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: AppColors.upshiftBlueSoft,
        borderRadius: BorderRadius.circular(26),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Image.asset('assets/icon/app_icon.png'),
      ),
    );
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _createMode = false;
  bool _obscure = true;
  bool _busy = false;
  String? _error;
  String? _info;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  bool _validEmail(String value) => value.contains('@') && value.contains('.');

  Future<void> _submit() async {
    final email = _email.text.trim();
    final password = _password.text;
    if (!_validEmail(email)) {
      setState(() {
        _error = 'Enter a valid email address.';
        _info = null;
      });
      return;
    }
    if (password.length < 6) {
      setState(() {
        _error = 'Password must be at least 6 characters.';
        _info = null;
      });
      return;
    }
    if (_createMode && password != _confirm.text) {
      setState(() {
        _error = 'The two passwords do not match.';
        _info = null;
      });
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    try {
      final auth = FirebaseAuth.instance;
      if (_createMode) {
        await auth.createUserWithEmailAndPassword(email: email, password: password);
        // The verification screen shows the result and lets the user retry.
        await sendVerificationEmail();
      } else {
        await auth.signInWithEmailAndPassword(email: email, password: password);
      }
      // On success AuthGate swaps this screen automatically.
    } on FirebaseAuthException catch (e) {
      if (mounted) setState(() => _error = authErrorMessage(e));
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Something went wrong. Check your internet connection and try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _forgotPassword() async {
    final email = _email.text.trim();
    if (!_validEmail(email)) {
      setState(() {
        _error = 'Type your email in the box above first, then tap Forgot password.';
        _info = null;
      });
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      if (mounted) {
        setState(() => _info = 'Password reset email sent to $email. Check your inbox and spam folder.');
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) setState(() => _error = authErrorMessage(e));
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not send the email. Check your internet connection.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                children: [
                  const _AuthLogo(),
                  const SizedBox(height: 18),
                  Text(
                    _createMode ? 'Create your account' : 'Sign in',
                    style: TextStyle(fontSize: 25, fontWeight: FontWeight.w900, color: scheme.onSurface),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    _createMode
                        ? 'Register with your email. You can start right away; the administrator must approve your account before data syncs.'
                        : 'Sign in to USYEI Monitor',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 24),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          TextField(
                            controller: _email,
                            keyboardType: TextInputType.emailAddress,
                            autofillHints: const [AutofillHints.email],
                            decoration: const InputDecoration(
                              labelText: 'Email',
                              prefixIcon: Icon(Icons.email_outlined),
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextField(
                            controller: _password,
                            obscureText: _obscure,
                            decoration: InputDecoration(
                              labelText: 'Password',
                              prefixIcon: const Icon(Icons.lock_outline_rounded),
                              suffixIcon: IconButton(
                                onPressed: () => setState(() => _obscure = !_obscure),
                                icon: Icon(_obscure ? Icons.visibility_rounded : Icons.visibility_off_rounded),
                              ),
                            ),
                            onSubmitted: (_) {
                              if (!_createMode && !_busy) _submit();
                            },
                          ),
                          if (_createMode) ...[
                            const SizedBox(height: 14),
                            TextField(
                              controller: _confirm,
                              obscureText: _obscure,
                              decoration: const InputDecoration(
                                labelText: 'Confirm password',
                                prefixIcon: Icon(Icons.lock_outline_rounded),
                              ),
                              onSubmitted: (_) {
                                if (!_busy) _submit();
                              },
                            ),
                          ],
                          if (_error != null) ...[
                            const SizedBox(height: 12),
                            Text(_error!, style: TextStyle(color: scheme.error, fontWeight: FontWeight.w600)),
                          ],
                          if (_info != null) ...[
                            const SizedBox(height: 12),
                            Text(_info!, style: TextStyle(color: AppColors.upshiftBlue, fontWeight: FontWeight.w600)),
                          ],
                          const SizedBox(height: 16),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton.icon(
                              onPressed: _busy ? null : _submit,
                              icon: _busy
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(strokeWidth: 2),
                                    )
                                  : Icon(_createMode ? Icons.person_add_alt_1_rounded : Icons.login_rounded),
                              label: Text(_createMode ? 'Create account' : 'Sign in'),
                            ),
                          ),
                          if (!_createMode)
                            TextButton(
                              onPressed: _busy ? null : _forgotPassword,
                              child: const Text('Forgot password?'),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => setState(() {
                              _createMode = !_createMode;
                              _error = null;
                              _info = null;
                            }),
                    child: Text(_createMode ? 'Already have an account? Sign in' : 'New here? Create an account'),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Internet is needed to sign in the first time. After that the app keeps working offline.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 11),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class VerifyEmailScreen extends StatefulWidget {
  const VerifyEmailScreen({super.key});

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  bool _busy = false;
  String? _error;
  String? _info;
  int _cooldown = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    // If no verification email went out recently (for example the first send
    // failed, or the person signed in with an account that is still
    // unverified), send one automatically after a short pause.
    Future.delayed(const Duration(seconds: 3), () {
      if (!mounted || _sendingVerification) return;
      final last = _lastVerificationSent;
      final recent = last != null && DateTime.now().difference(last) < const Duration(minutes: 2);
      if (!recent) _resend();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startCooldown() {
    _timer?.cancel();
    setState(() => _cooldown = 60);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() => _cooldown = _cooldown - 1);
      if (_cooldown <= 0) t.cancel();
    });
  }

  Future<void> _resend() async {
    if (_cooldown > 0) return;
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    final problem = await sendVerificationEmail();
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (problem == null) {
        _info = 'Verification email sent at ${TimeOfDay.now().format(context)}. '
            'Check your inbox AND your Spam/Junk folder.';
      } else {
        _error = problem;
      }
    });
    if (problem == null) _startCooldown();
  }

  Future<void> _checkVerified() async {
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    try {
      final user = FirebaseAuth.instance.currentUser;
      await user?.reload();
      final refreshed = FirebaseAuth.instance.currentUser;
      if (refreshed != null && refreshed.emailVerified) {
        // Refresh the access token so the cloud rules see "email verified".
        await refreshed.getIdToken(true);
        if (!mounted) return;
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const AuthGate()),
          (route) => false,
        );
        return;
      }
      if (mounted) setState(() => _error = 'Not verified yet. Open the link in the email first, then tap this again.');
    } on FirebaseAuthException catch (e) {
      if (mounted) setState(() => _error = authErrorMessage(e));
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not check. Check your internet connection.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final email = FirebaseAuth.instance.currentUser?.email ?? 'your email';
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                children: [
                  const _AuthLogo(),
                  const SizedBox(height: 18),
                  Text(
                    'Verify your email',
                    style: TextStyle(fontSize: 25, fontWeight: FontWeight.w900, color: scheme.onSurface),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'We are sending a verification link to\n$email\n\nOpen the email, tap the link, then come back here and tap "I\'ve verified".\nIt can take a few minutes and often lands in Spam/Junk.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 24),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          if (_error != null) ...[
                            Text(_error!, style: TextStyle(color: scheme.error, fontWeight: FontWeight.w600)),
                            const SizedBox(height: 12),
                          ],
                          if (_info != null) ...[
                            Text(_info!, style: TextStyle(color: AppColors.upshiftBlue, fontWeight: FontWeight.w600)),
                            const SizedBox(height: 12),
                          ],
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton.icon(
                              onPressed: _busy ? null : _checkVerified,
                              icon: const Icon(Icons.verified_rounded),
                              label: const Text("I've verified - continue"),
                            ),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: (_busy || _cooldown > 0) ? null : _resend,
                              icon: const Icon(Icons.forward_to_inbox_rounded),
                              label: Text(_cooldown > 0 ? 'Resend email (wait $_cooldown s)' : 'Resend email'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextButton(
                    onPressed: _busy ? null : () => signOutAndRestart(context),
                    child: const Text('Use a different account'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
