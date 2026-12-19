import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:hive_ce/hive.dart';

import '../models/activity.dart';
import '../models/program.dart';
import '../models/student.dart';
import 'photo_tools.dart';

/// Offline-first cloud sync between the local Hive database and Firestore.
///
/// * The phone's local database is always the working copy, so the app keeps
///   working with no internet.
/// * Every local save/delete is also sent to Firestore. Firestore queues the
///   write while offline and delivers it automatically when internet returns.
/// * Changes made on other phones are received through live listeners and
///   merged into the local database. Last change wins (by `updatedAt`).
/// * Deletes are sent as "tombstones" so other phones learn about them.
/// * Only users approved as `staff` or `admin` can sync (see firestore.rules).
/// * Student photos sync too, as small JPEGs (about 20-40 KB each). A photo is
///   only re-sent when it changes.
class CloudSync {
  CloudSync._();

  static const List<String> collections = ['students', 'attendance', 'programs', 'activities'];

  /// unknown | pending | staff | admin | unavailable | signedOut
  static final ValueNotifier<String> role = ValueNotifier<String>('unknown');
  static final ValueNotifier<String> status = ValueNotifier<String>('Not started');
  static final ValueNotifier<int> changes = ValueNotifier<int>(0);
  static final ValueNotifier<DateTime?> lastSync = ValueNotifier<DateTime?>(null);

  static StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _roleSub;
  static final List<StreamSubscription<QuerySnapshot<Map<String, dynamic>>>> _dataSubs = [];
  static Timer? _debounce;
  static bool _registering = false;

  static bool get firebaseUp => Firebase.apps.isNotEmpty;
  static User? get user => firebaseUp ? FirebaseAuth.instance.currentUser : null;
  static FirebaseFirestore get _db => FirebaseFirestore.instance;

  static bool get enabled => Hive.box('settings').get('cloudSync', defaultValue: true) != false;
  static bool get isApproved => role.value == 'admin' || role.value == 'staff';
  static bool get _canPush => user != null && enabled && isApproved;

  static Future<void> setEnabled(bool value) async {
    await Hive.box('settings').put('cloudSync', value);
    if (value) {
      await start();
    } else {
      stop(keepRole: true);
      status.value = 'Cloud sync is switched off';
    }
  }

  // ---------------------------------------------------------------------------
  // Start / stop
  // ---------------------------------------------------------------------------

  static Future<void> start() async {
    stop(keepRole: true);
    if (!firebaseUp) {
      role.value = 'unavailable';
      status.value = 'Cloud is not available in this build';
      return;
    }
    final u = user;
    if (u == null) {
      role.value = 'signedOut';
      status.value = 'Not signed in';
      return;
    }
    if (!enabled) {
      status.value = 'Cloud sync is switched off';
      return;
    }

    // Use the last known role while offline so approved staff keep syncing.
    final cached = '${Hive.box('settings').get('cloudRole', defaultValue: 'unknown')}';
    if (role.value == 'unknown' || role.value == 'signedOut') role.value = cached;
    status.value = 'Connecting...';

    final ref = _db.collection('users').doc(u.uid);
    try {
      final snap = await ref.get().timeout(const Duration(seconds: 12));
      if (!snap.exists) await _registerUser(ref, u);
    } catch (e) {
      debugPrint('Cloud sync: could not check account yet ($e)');
      status.value = 'Offline - changes are saved on this phone and will sync later';
    }

    _roleSub = ref.snapshots().listen(
      (doc) {
        if (!doc.exists && !doc.metadata.isFromCache && !_registering) {
          // First time online for this account: create its record.
          final current = user;
          if (current != null) {
            _registering = true;
            _registerUser(ref, current).whenComplete(() => _registering = false);
          }
          return;
        }
        final data = doc.data();
        final newRole = '${data?['role'] ?? (doc.exists ? 'pending' : role.value)}';
        role.value = newRole;
        Hive.box('settings').put('cloudRole', newRole);
        if (isApproved) {
          _startDataListeners();
        } else {
          _stopDataListeners();
          status.value = newRole == 'pending'
              ? 'Waiting for the administrator to approve your account'
              : 'Cloud sync not available';
        }
      },
      onError: (Object e) {
        debugPrint('Cloud sync: role listener error $e');
        status.value = 'Could not reach the cloud right now';
      },
    );
  }

  static void stop({bool keepRole = false}) {
    _roleSub?.cancel();
    _roleSub = null;
    _stopDataListeners();
    _debounce?.cancel();
    _debounce = null;
    if (!keepRole) {
      role.value = 'unknown';
      status.value = 'Signed out';
    }
  }

  /// The very first account ever created becomes the administrator. Everyone
  /// after that starts as `pending` until an administrator approves them.
  static Future<void> _registerUser(DocumentReference<Map<String, dynamic>> ref, User u) async {
    final email = u.email ?? '';
    try {
      final batch = _db.batch();
      batch.set(_db.collection('config').doc('bootstrap'), {
        'claimedBy': u.uid,
        'email': email,
        'at': FieldValue.serverTimestamp(),
      });
      batch.set(ref, {'email': email, 'role': 'admin', 'createdAt': FieldValue.serverTimestamp()});
      await batch.commit().timeout(const Duration(seconds: 15));
    } on TimeoutException {
      status.value = 'Offline - will finish setting up your account when connected';
    } catch (_) {
      // An administrator already exists, so join as a pending user instead.
      try {
        await ref
            .set({'email': email, 'role': 'pending', 'createdAt': FieldValue.serverTimestamp()})
            .timeout(const Duration(seconds: 15));
      } catch (e) {
        debugPrint('Cloud sync: could not create user record ($e)');
      }
    }
  }

  static void _startDataListeners() {
    if (_dataSubs.isNotEmpty) return;
    status.value = 'Syncing...';
    pushAllUnsynced();
    for (final col in collections) {
      _dataSubs.add(
        _db.collection(col).snapshots().listen(
          (snap) async {
            for (final change in snap.docChanges) {
              final doc = change.doc;
              if (doc.metadata.hasPendingWrites) continue; // our own echo
              final data = doc.data();
              if (data == null) continue;
              try {
                await _applyRemote(col, data, hardDeleted: change.type == DocumentChangeType.removed);
              } catch (e) {
                debugPrint('Cloud sync: could not apply $col/${doc.id}: $e');
              }
            }
            lastSync.value = DateTime.now();
            status.value = snap.metadata.isFromCache ? 'Showing saved data - waiting for internet' : 'Synced';
          },
          onError: (Object e) {
            debugPrint('Cloud sync: $col listener error $e');
            status.value = 'Sync problem: ${e is FirebaseException ? e.code : e}';
          },
        ),
      );
    }
  }

  static void _stopDataListeners() {
    for (final sub in _dataSubs) {
      sub.cancel();
    }
    _dataSubs.clear();
  }

  /// Re-checks the connection and uploads anything not yet sent.
  static Future<void> syncNow() async {
    await start();
  }

  // ---------------------------------------------------------------------------
  // Local -> cloud (called by the data services after every local change)
  // ---------------------------------------------------------------------------

  static String _safe(String key) => key.replaceAll('/', '_');

  static Map<String, dynamic> _payload(String col, Map source) {
    final data = Map<String, dynamic>.from(source);
    if (col == 'students') {
      data['hasPhoto'] = '${data['photoBase64'] ?? ''}'.isNotEmpty;
      data.remove('photoBase64');
    }
    return data;
  }

  static void push(String col, String key, Map source) {
    try {
      final meta = Hive.box('sync_meta');
      if (!_canPush) {
        // Not approved / offline-unknown: remember it still needs uploading.
        meta.delete('$col|$key');
        meta.delete('del|$col|$key');
        return;
      }
      final ts = DateTime.now().millisecondsSinceEpoch;
      meta.put('$col|$key', ts);
      meta.delete('del|$col|$key');
      final data = <String, dynamic>{
        ..._payload(col, source),
        'key': key,
        'deleted': false,
        'updatedAt': ts,
        'updatedBy': user?.email ?? '',
      };
      if (col == 'students') {
        unawaited(_sendStudent(key, source, data));
      } else {
        _send(col, key, data);
      }
    } catch (e) {
      debugPrint('Cloud sync: push failed $e');
    }
  }

  static void remove(String col, String key) {
    try {
      final meta = Hive.box('sync_meta');
      final ts = DateTime.now().millisecondsSinceEpoch;
      if (!_canPush) {
        meta.delete('$col|$key');
        meta.put('del|$col|$key', ts);
        return;
      }
      meta.put('$col|$key', ts);
      meta.delete('del|$col|$key');
      _send(col, key, {
        'key': key,
        'deleted': true,
        'updatedAt': ts,
        'updatedBy': user?.email ?? '',
      });
    } catch (e) {
      debugPrint('Cloud sync: remove failed $e');
    }
  }

  /// A short fingerprint of a photo, used to tell whether it changed.
  static String _photoSig(String photo) {
    if (photo.isEmpty) return 'none';
    if (photo.length < 96) return photo;
    return '${photo.length}:${photo.substring(0, 48)}:${photo.substring(photo.length - 48)}';
  }

  /// Sends a student, attaching the (shrunk) photo only when it has changed.
  static Future<void> _sendStudent(String key, Map source, Map<String, dynamic> data) async {
    final meta = Hive.box('sync_meta');
    final photo = '${source['photoBase64'] ?? ''}';
    final sig = _photoSig(photo);
    final payload = Map<String, dynamic>.from(data);
    final photoChanged = meta.get('photo|$key') != sig;
    if (photoChanged) {
      var small = await shrinkPhotoBase64(photo);
      if (small.length > 800000) small = ''; // would not fit in one cloud record
      payload['photoBase64'] = small;
      payload['hasPhoto'] = small.isNotEmpty;
    }
    _send('students', key, payload);
    if (photoChanged) await meta.put('photo|$key', sig);
  }

  static void _send(String col, String key, Map<String, dynamic> data) {
    unawaited(
      _db.collection(col).doc(_safe(key)).set(data, SetOptions(merge: true)).catchError((Object e) {
        debugPrint('Cloud sync: send failed $e');
      }),
    );
  }

  /// Uploads local records that were never sent (for example data entered
  /// before cloud sync existed, or changes made while waiting for approval).
  static void pushAllUnsynced() {
    if (!_canPush) return;
    try {
      final meta = Hive.box('sync_meta');
      for (final col in collections) {
        final box = Hive.box(col);
        for (final k in box.keys.toList()) {
          final key = '$k';
          final value = box.get(k);
          if (meta.containsKey('$col|$key')) {
            // Already synced. Students may still need their photo uploaded once.
            if (col == 'students' && value is Map) {
              final photo = '${value['photoBase64'] ?? ''}';
              final neverSent = !meta.containsKey('photo|$key');
              final changed = meta.get('photo|$key') != _photoSig(photo);
              if (photo.isNotEmpty && (neverSent || changed)) push(col, key, value);
            }
            continue;
          }
          if (value is Map) push(col, key, value);
        }
      }
      final pendingDeletes = meta.keys.where((k) => '$k'.startsWith('del|')).map((k) => '$k').toList();
      for (final k in pendingDeletes) {
        final parts = k.split('|');
        if (parts.length < 3) continue;
        remove(parts[1], parts.sublist(2).join('|'));
      }
    } catch (e) {
      debugPrint('Cloud sync: pushAllUnsynced failed $e');
    }
  }

  // ---------------------------------------------------------------------------
  // Cloud -> local
  // ---------------------------------------------------------------------------

  static Future<void> _applyRemote(String col, Map<String, dynamic> d, {required bool hardDeleted}) async {
    final key = '${d['key'] ?? d['id'] ?? ''}'.trim();
    if (key.isEmpty) return;

    final meta = Hive.box('sync_meta');
    final remoteTs = (d['updatedAt'] as num?)?.toInt() ?? 0;
    final localTs = (meta.get('$col|$key') as num?)?.toInt() ?? 0;
    if (!hardDeleted && remoteTs <= localTs) return; // our copy is as new or newer

    final box = Hive.box(col);
    if (hardDeleted || d['deleted'] == true) {
      await box.delete(key);
      await meta.put('$col|$key', remoteTs);
      _markChanged();
      return;
    }

    switch (col) {
      case 'students':
        final local = box.get(key);
        final map = Student.fromMap(d).toMap();
        // Records from older app versions carry no photo field: keep ours.
        map['photoBase64'] = d.containsKey('photoBase64')
            ? '${d['photoBase64'] ?? ''}'
            : (local is Map ? '${local['photoBase64'] ?? ''}' : '');
        await box.put(key, map);
        await meta.put('photo|$key', _photoSig('${map['photoBase64']}'));
        break;
      case 'attendance':
        final studentId = '${d['studentId'] ?? ''}'.trim();
        final date = '${d['date'] ?? ''}'.trim();
        if (studentId.isEmpty || date.isEmpty) return;
        await box.put(key, {
          'studentId': studentId,
          'date': date,
          'timestamp': '${d['timestamp'] ?? ''}',
        });
        break;
      case 'programs':
        await box.put(key, UseyiProgram.fromMap(d).toMap());
        break;
      case 'activities':
        await box.put(key, UseyiActivity.fromMap(d).toMap());
        break;
      default:
        return;
    }
    await meta.put('$col|$key', remoteTs);
    _markChanged();
  }

  /// Tells the UI to refresh, at most about once per second.
  static void _markChanged() {
    _debounce ??= Timer(const Duration(seconds: 1), () {
      _debounce = null;
      changes.value = changes.value + 1;
    });
  }
}
