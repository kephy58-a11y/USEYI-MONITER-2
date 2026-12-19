import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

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
    default:
      return 'Could not complete that (${e.code}). Please try again.';
  }
}

/// Signs out and returns to the login flow.
Future<void> signOutAndRestart(BuildContext context) async {
  final nav = Navigator.of(context);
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
/// not signed in -> login, signed in but unverified -> verify email,
/// verified -> staff PIN screen. If Firebase is unavailable the app still
/// works locally and goes straight to the PIN screen.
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
        final cred = await auth.createUserWithEmailAndPassword(email: email, password: password);
        await cred.user?.sendEmailVerification();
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
                        ? 'Register with your email to use USYEI Monitor'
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

  Future<void> _resend() async {
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    try {
      await FirebaseAuth.instance.currentUser?.sendEmailVerification();
      if (mounted) setState(() => _info = 'Verification email sent again. Check your inbox and spam folder.');
    } on FirebaseAuthException catch (e) {
      if (mounted) setState(() => _error = authErrorMessage(e));
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not send the email. Check your internet connection.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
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
                    'We sent a verification link to\n$email\n\nOpen the email, tap the link, then come back here.',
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
                              onPressed: _busy ? null : _resend,
                              icon: const Icon(Icons.forward_to_inbox_rounded),
                              label: const Text('Resend email'),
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
