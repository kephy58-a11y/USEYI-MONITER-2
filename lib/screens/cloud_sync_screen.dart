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
  String _roleExplanation(String role) {
    switch (role) {
      case 'admin':
        return 'Administrator: you can sync data and approve other staff.';
      case 'staff':
        return 'Approved staff: your data syncs to the cloud.';
      case 'pending':
        return 'Waiting for approval. Ask your administrator to open Cloud Sync on their phone and approve your email.';
      case 'unavailable':
        return 'This build is not connected to Firebase.';
      case 'signedOut':
        return 'You are not signed in.';
      default:
        return 'Checking your account...';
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
                        label: Text(role.toUpperCase()),
                        backgroundColor: AppColors.upshiftBlueSoft,
                      ),
                      const SizedBox(height: 6),
                      Text(_roleExplanation(role), style: TextStyle(color: scheme.onSurfaceVariant)),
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

/// Administrator-only list of accounts with a role selector.
class _TeamCard extends StatelessWidget {
  const _TeamCard();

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
              'New accounts appear as PENDING. Set them to STAFF to let them sync.',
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
                final docs = snapshot.data!.docs;
                if (docs.isEmpty) return const Text('No accounts yet.');
                return Column(
                  children: [
                    for (final doc in docs)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text('${doc.data()['email'] ?? doc.id}', maxLines: 1, overflow: TextOverflow.ellipsis),
                        trailing: DropdownButton<String>(
                          value: ['pending', 'staff', 'admin'].contains(doc.data()['role']) ? '${doc.data()['role']}' : 'pending',
                          underline: const SizedBox.shrink(),
                          items: const [
                            DropdownMenuItem(value: 'pending', child: Text('Pending')),
                            DropdownMenuItem(value: 'staff', child: Text('Staff')),
                            DropdownMenuItem(value: 'admin', child: Text('Admin')),
                          ],
                          onChanged: doc.id == myUid
                              ? null
                              : (value) {
                                  if (value == null) return;
                                  doc.reference.update({'role': value});
                                },
                        ),
                      ),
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
