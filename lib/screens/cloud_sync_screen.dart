import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../services/cloud_sync.dart';
import '../theme/app_colors.dart';
import 'auth_gate.dart';

class CloudSyncScreen extends StatefulWidget {
  const CloudSyncScreen({super.key});

  @override
  State<CloudSyncScreen> createState() => _CloudSyncScreenState();
}

class _CloudSyncScreenState extends State<CloudSyncScreen> {
  String _roleLabel(String role) {
    if (role == 'unknown') {
      final last = CloudSync.lastKnownRole;
      if (last == 'admin' || last == 'staff' || last == 'pending') {
        return '${last.toUpperCase()} (last known - not confirmed)';
      }
      return 'NOT CONFIRMED';
    }
    return role.toUpperCase();
  }

  String _roleExplanation(String role) {
    switch (role) {
      case 'admin':
        return 'Administrator: you can sync data and approve other staff.';
      case 'staff':
        return 'Approved staff: your data syncs to the cloud.';
      case 'pending':
        return 'Waiting for approval. Ask your administrator to open Cloud Sync on their phone and approve your email.';
      case 'blocked':
        return 'Your account has been blocked by the administrator. Contact them if this is a mistake.';
      case 'unavailable':
        return 'This build is not connected to Firebase.';
      case 'signedOut':
        return 'You are not signed in.';
      default:
        final last = CloudSync.lastKnownRole;
        if (last == 'admin' || last == 'staff' || last == 'pending') {
          return 'The server has not confirmed your account yet, so cloud sync is paused. '
              'The role shown is what this phone last saw, not a live check. Your records are safe on this phone '
              'and upload when you are online. Tap Sync now when you have internet.';
        }
        return 'Checking your account... If this stays here, tap Sync now when you have internet.';
    }
  }

  /// Optional email verification (some mail providers never receive Firebase emails).
  Widget _verifyCard() {
    final user = CloudSync.user;
    if (user == null || user.emailVerified) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Email not verified', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
              const SizedBox(height: 4),
              Text(
                'Verification is optional. Your administrator approves accounts, so you can use the app either way. If you want to verify, tap Send and check Spam/Junk too.',
                style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () async {
                        final problem = await sendVerificationEmail();
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(problem ?? 'Email sent. Check your inbox and Spam folder.')),
                        );
                      },
                      child: const Text('Send email'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () async {
                        try {
                          await FirebaseAuth.instance.currentUser?.reload();
                          await FirebaseAuth.instance.currentUser?.getIdToken(true);
                        } catch (_) {}
                        if (mounted) setState(() {});
                      },
                      child: const Text("I've verified"),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Cloud Sync')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ValueListenableBuilder<String>(
            valueListenable: CloudSync.role,
            builder: (context, role, _) {
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.cloud_sync_rounded, color: AppColors.upshiftBlue),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              CloudSync.user?.email ?? 'Not signed in',
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Chip(
                        label: Text(_roleLabel(role)),
                        backgroundColor: AppColors.upshiftBlueSoft,
                      ),
                      const SizedBox(height: 6),
                      Text(_roleExplanation(role), style: TextStyle(color: scheme.onSurfaceVariant)),
                      ValueListenableBuilder<String>(
                        valueListenable: CloudSync.detail,
                        builder: (context, detail, _) {
                          final uid = CloudSync.user?.uid ?? '';
                          if (detail.isEmpty && role != 'unknown') return const SizedBox.shrink();
                          return Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: SelectableText(
                              [
                                if (detail.isNotEmpty) detail,
                                if (uid.isNotEmpty) 'Account ID: $uid',
                              ].join('\n'),
                              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 11),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 12),
          _verifyCard(),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Cloud sync', style: TextStyle(fontWeight: FontWeight.w800)),
                    subtitle: const Text('Turn off to save mobile data. Everything stays on this phone and keeps working.'),
                    value: CloudSync.enabled,
                    onChanged: (value) async {
                      await CloudSync.setEnabled(value);
                      if (mounted) setState(() {});
                    },
                  ),
                  const Divider(),
                  ValueListenableBuilder<String>(
                    valueListenable: CloudSync.status,
                    builder: (context, status, _) => Text(status, style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(height: 4),
                  ValueListenableBuilder<DateTime?>(
                    valueListenable: CloudSync.lastSync,
                    builder: (context, time, _) => Text(
                      time == null ? 'Not synced yet in this session' : 'Last update received: ${DateFormat('d MMM, HH:mm').format(time)}',
                      style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () async {
                        await CloudSync.syncNow();
                        if (mounted) setState(() {});
                      },
                      icon: const Icon(Icons.sync_rounded),
                      label: const Text('Sync now'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Students (with photos), attendance, programmes and activities sync. Photos are shrunk to about 20-40 KB each. The first sync on a new phone downloads every photo once.',
                    style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
          ValueListenableBuilder<String>(
            valueListenable: CloudSync.role,
            builder: (context, role, _) {
              if (role != 'admin') return const SizedBox.shrink();
              return const Padding(
                padding: EdgeInsets.only(top: 12),
                child: _TeamCard(),
              );
            },
          ),
          if (CloudSync.firebaseUp) ...[
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: () => signOutAndRestart(context),
              icon: const Icon(Icons.logout_rounded),
              label: const Text('Sign out'),
            ),
          ],
        ],
      ),
    );
  }
}

/// Administrator-only list of accounts: approve, promote, block or delete.
class _TeamCard extends StatelessWidget {
  const _TeamCard();

  Color _roleColor(String role) {
    switch (role) {
      case 'admin':
        return AppColors.upshiftBlue;
      case 'staff':
        return AppColors.present;
      case 'blocked':
        return AppColors.absent;
      default:
        return AppColors.upshiftOrangeDark;
    }
  }

  void _toast(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _setRole(BuildContext context, DocumentSnapshot<Map<String, dynamic>> doc, String role, String done) async {
    try {
      await doc.reference.update({'role': role});
      if (context.mounted) _toast(context, done);
    } catch (e) {
      if (context.mounted) _toast(context, 'Could not change this account: $e');
    }
  }

  Future<void> _confirm(
    BuildContext context, {
    required String title,
    required String message,
    required String action,
    required Future<void> Function() run,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: Text(action)),
        ],
      ),
    );
    if (ok == true) await run();
  }

  Future<void> _onAction(BuildContext context, DocumentSnapshot<Map<String, dynamic>> doc, String action) async {
    final email = '${doc.data()?['email'] ?? doc.id}';
    switch (action) {
      case 'staff':
        await _setRole(context, doc, 'staff', '$email approved as staff.');
        break;
      case 'pending':
        await _setRole(context, doc, 'pending', '$email is pending again.');
        break;
      case 'admin':
        await _confirm(
          context,
          title: 'Make administrator?',
          message: '$email will be able to approve, block and delete accounts and see all data.',
          action: 'Make admin',
          run: () => _setRole(context, doc, 'admin', '$email is now an administrator.'),
        );
        break;
      case 'blocked':
        await _confirm(
          context,
          title: 'Block this account?',
          message: '$email will immediately lose access to cloud data. Their phone keeps only what it already stored.',
          action: 'Block',
          run: () => _setRole(context, doc, 'blocked', '$email is blocked.'),
        );
        break;
      case 'delete':
        await _confirm(
          context,
          title: 'Delete this account record?',
          message: '$email will be removed from this list and lose cloud access. '
              'Their login still exists: if they open the app again they appear here as pending. '
              'To keep someone out for good, use Block instead.',
          action: 'Delete',
          run: () async {
            try {
              await doc.reference.delete();
              if (context.mounted) _toast(context, '$email removed.');
            } catch (e) {
              if (context.mounted) _toast(context, 'Could not delete: $e');
            }
          },
        );
        break;
    }
  }

  List<PopupMenuEntry<String>> _menuFor(String role) {
    final items = <PopupMenuEntry<String>>[];
    if (role != 'staff') items.add(PopupMenuItem(value: 'staff', child: Text(role == 'admin' ? 'Make staff (remove admin)' : 'Approve as staff')));
    if (role != 'admin') items.add(const PopupMenuItem(value: 'admin', child: Text('Make administrator')));
    if (role == 'staff' || role == 'admin') items.add(const PopupMenuItem(value: 'pending', child: Text('Set back to pending')));
    if (role == 'blocked') {
      items.add(const PopupMenuItem(value: 'pending', child: Text('Unblock (set to pending)')));
    } else {
      items.add(const PopupMenuItem(value: 'blocked', child: Text('Block')));
    }
    items.add(const PopupMenuDivider());
    items.add(const PopupMenuItem(value: 'delete', child: Text('Delete record')));
    return items;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final myUid = CloudSync.user?.uid;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Team members', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
            const SizedBox(height: 4),
            Text(
              'New accounts start as PENDING and cannot sync until you approve them. Use the menu on each row to approve, block or delete.',
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
            ),
            const SizedBox(height: 8),
            StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance.collection('users').snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Text('Could not load the team list right now.');
                }
                if (!snapshot.hasData) {
                  return const Padding(
                    padding: EdgeInsets.all(12),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                final docs = snapshot.data!.docs.toList();
                if (docs.isEmpty) return const Text('No accounts yet.');
                int rank(String role) => role == 'pending' ? 0 : (role == 'blocked' ? 3 : (role == 'staff' ? 1 : 2));
                docs.sort((a, b) {
                  final byRole = rank('${a.data()['role']}').compareTo(rank('${b.data()['role']}'));
                  if (byRole != 0) return byRole;
                  return '${a.data()['email']}'.compareTo('${b.data()['email']}');
                });
                final pending = docs.where((d) => '${d.data()['role']}' == 'pending').length;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (pending > 0)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(
                          '$pending account${pending == 1 ? '' : 's'} waiting for approval',
                          style: TextStyle(color: AppColors.upshiftOrangeDark, fontWeight: FontWeight.w800),
                        ),
                      ),
                    for (final doc in docs)
                      Builder(builder: (context) {
                        final role = '${doc.data()['role'] ?? 'pending'}';
                        final email = '${doc.data()['email'] ?? doc.id}';
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            backgroundColor: _roleColor(role).withValues(alpha: .15),
                            foregroundColor: _roleColor(role),
                            child: Text(email.isEmpty ? '?' : email[0].toUpperCase()),
                          ),
                          title: Text(email, maxLines: 1, overflow: TextOverflow.ellipsis),
                          subtitle: Text(
                            doc.id == myUid ? '${role.toUpperCase()} (you)' : role.toUpperCase(),
                            style: TextStyle(color: _roleColor(role), fontWeight: FontWeight.w800, fontSize: 12),
                          ),
                          trailing: doc.id == myUid
                              ? null
                              : PopupMenuButton<String>(
                                  tooltip: 'Manage account',
                                  onSelected: (action) => _onAction(context, doc, action),
                                  itemBuilder: (_) => _menuFor(role),
                                ),
                        );
                      }),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
