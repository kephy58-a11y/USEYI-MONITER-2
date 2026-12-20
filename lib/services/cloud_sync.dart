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

  /// True only when the server has confirmed this account's role in this session.
  static final ValueNotifier<bool> confirmed = ValueNotifier<bool>(false);

  /// Technical reason shown on the Cloud Sync screen when the server could not be reached.
  static final ValueNotifier<String> detail = ValueNotifier<String>('');

  static Timer? _retry;
  static bool _checking = false;

  /// The role the server last confirmed on this phone. Display only: it is
  /// never used to allow cloud access.
  static String get lastKnownRole => '${Hive.box('settings').get('cloudRole', defaultValue: 'unknown')}';

  static StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _roleSub;
  static final List<StreamSubscription<QuerySnapshot<Map<String, dynamic>>>> _dataSubs = [];
  static Timer? _debounce;
  static bool _registering = false;

  static bool get firebaseUp => Firebase.apps.isNotEmpty;
  static User? get user => firebaseUp ? FirebaseAuth.instance.currentUser : null;
  static FirebaseFirestore get _db => FirebaseFirestore.instance;

  static bool get enabled => Hive.box('settings').get('cloudSync', defaultValue: true) != false;
  static bool get isApproved => role.value == 'admin' || role.value == 'staff';
  // Never use a cached role as proof of cloud permission. Firestore rules are
  // authoritative; only an administrator-approved role permits cloud writes.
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
    confirmed.value = false;
    detail.value = '';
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

    // A role remembered on this phone is never trusted for cloud access.
    // Only a role confirmed by the server in this session counts.
    role.value = 'unknown';
    status.value = 'Checking account approval...';

    final ref = _db.collection('users').doc(u.uid);
    final settings = Hive.box('settings');
    final registeredKey = 'cloudRegistered|${u.uid}';

    await _checkServer(ref, u);

    // includeMetadataChanges is essential: without it the "confirmed by the
    // server" snapshot is never delivered when the data has not changed, and
    // sync would stay paused even though the phone is online.
    _roleSub = ref.snapshots(includeMetadataChanges: true).listen(
      (doc) {
        // A snapshot not yet confirmed by the server may be stale (an
        // administrator may have just blocked this account). Ignore it; the
        // confirmed snapshot follows as soon as the phone is online.
        if (doc.metadata.isFromCache) return;

        if (!doc.exists) {
          if (settings.get(registeredKey) == true) {
            // The record was removed by an administrator.
            role.value = 'blocked';
            confirmed.value = true;
            _stopDataListeners();
            status.value = 'Account access was removed. Contact the administrator.';
          } else if (!_registering) {
            // First time online for this account (it was created while offline).
            _registering = true;
            _registerUser(ref, u).whenComplete(() => _registering = false);
          }
          return;
        }

        unawaited(settings.put(registeredKey, true));
        detail.value = '';
        _applyRoleSnapshot(doc);
        _onRoleKnown();
      },
      onError: (Object e) {
        debugPrint('Cloud sync: role listener error $e');
        if (e is FirebaseException) detail.value = 'Server said: ${e.code}';
        if (!confirmed.value) status.value = 'Could not reach the cloud right now';
      },
    );

    // While the server has not confirmed the role, try again every 30 seconds
    // (cheap: it fails fast when there is no internet).
    _retry = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!confirmed.value && enabled && user != null) _checkServer(ref, u);
    });
  }

  /// Asks the server (not the cache) for this account's record.
  static Future<void> _checkServer(DocumentReference<Map<String, dynamic>> ref, User u) async {
    if (_checking) return;
    _checking = true;
    try {
      final snap = await ref.get(const GetOptions(source: Source.server)).timeout(const Duration(seconds: 30));
      if (snap.exists) {
        unawaited(Hive.box('settings').put('cloudRegistered|${u.uid}', true));
        detail.value = '';
        _applyRoleSnapshot(snap);
        _onRoleKnown();
      } else {
        detail.value = 'No account record on the server yet - registering it now.';
        await _registerUser(ref, u);
      }
    } on TimeoutException {
      detail.value = 'The server did not answer in time (weak or no internet). Retrying automatically.';
      _markUnconfirmed('Cannot reach the server - cloud sync paused (your data is safe on this phone)');
    } on FirebaseException catch (e) {
      detail.value = 'Server said: ${e.code}${e.message == null ? '' : ' - ${e.message}'}';
      _markUnconfirmed(e.code == 'permission-denied'
          ? 'The server refused to show your account record (check the Firestore rules)'
          : 'Cannot reach the server - cloud sync paused (your data is safe on this phone)');
    } catch (e) {
      detail.value = '$e';
      _markUnconfirmed('Cannot reach the server - cloud sync paused (your data is safe on this phone)');
    } finally {
      _checking = false;
    }
  }

  static void _markUnconfirmed(String message) {
    role.value = 'unknown';
    confirmed.value = false;
    status.value = message;
  }

  /// Starts or stops syncing according to the server-confirmed role.
  static void _onRoleKnown() {
    if (isApproved) {
      _startDataListeners();
      return;
    }
    _stopDataListeners();
    status.value = role.value == 'pending'
        ? 'Waiting for the administrator to approve your account'
        : 'Your account has been blocked by the administrator';
  }

  static void _applyRoleSnapshot(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();
    final raw = '${data?['role'] ?? 'pending'}'.trim().toLowerCase();
    final allowed = raw == 'admin' || raw == 'staff';
    final next = allowed ? raw : (raw == 'pending' ? 'pending' : 'blocked');
    role.value = next;
    confirmed.value = true;
    // Keep a display hint only; start() never trusts this cached value.
    unawaited(Hive.box('settings').put('cloudRole', next));
  }

  static void stop({bool keepRole = false}) {
    _roleSub?.cancel();
    _roleSub = null;
    _retry?.cancel();
    _retry = null;
    _stopDataListeners();
    _debounce?.cancel();
    _debounce = null;
    if (!keepRole) {
      role.value = 'unknown';
      confirmed.value = false;
      status.value = 'Signed out';
    }
  }

  /// Every account created by the public app starts as pending. Admin roles
  /// must be assigned by an existing administrator (or trusted Admin SDK).
  static Future<void> _registerUser(DocumentReference<Map<String, dynamic>> ref, User u) async {
    try {
      await ref.set({
        'email': u.email ?? '',
        'role': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
      }).timeout(const Duration(seconds: 15));
      unawaited(Hive.box('settings').put('cloudRegistered|${u.uid}', true));
      role.value = 'pending';
      confirmed.value = true;
      status.value = 'Waiting for administrator approval';
    } catch (e) {
      debugPrint('Cloud sync: could not create pending user record ($e)');
      detail.value = e is FirebaseException ? 'Server said: ${e.code}' : '$e';
      status.value = 'Could not register for approval. Check connection or contact admin.';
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
