import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import '../models/notice.dart';
import 'database_helper.dart';

class NoticeService {
  final DatabaseReference _db = FirebaseDatabase.instanceFor(
    app: FirebaseDatabase.instance.app,
    databaseURL: 'https://mubs-noticeboard-default-rtdb.firebaseio.com',
  ).ref();
  final DatabaseHelper _localDb = DatabaseHelper();
  final Connectivity _connectivity = Connectivity();

  DatabaseReference _noticesRef() => _db.child('notices');

  /// Returns a Firebase query for real-time streaming (used by AdminDashboard).
  Query noticesQuery({String? category}) {
    if (category == null || category == 'All') {
      return _noticesRef().orderByChild('createdAt');
    }
    return _noticesRef().orderByChild('category').equalTo(category);
  }

  Future<bool> _isOnline() async {
    final results = await _connectivity.checkConnectivity();
    return results.any((r) => r != ConnectivityResult.none);
  }

  /// Offline-first: returns local cache immediately, then syncs from cloud in background.
  Future<List<Notice>> getNotices({String? category}) async {
    final localNotices = await _localDb.getNotices(category: category);
    if (localNotices.isNotEmpty) {
      if (await _isOnline()) {
        _syncNoticesFromCloud(category: category);
      }
      return localNotices;
    } else {
      if (await _isOnline()) {
        return await _fetchAndCacheNotices(category: category);
      }
      return [];
    }
  }

  /// Fetches all notices from Firebase and caches them locally.
  Future<List<Notice>> _fetchAndCacheNotices({String? category}) async {
    final query = category == null || category == 'All'
        ? _noticesRef().orderByChild('createdAt')
        : _noticesRef().orderByChild('category').equalTo(category);

    final snapshot = await query.get();
    if (!snapshot.exists) return [];

    final notices = <Notice>[];
    final data = Map<dynamic, dynamic>.from(snapshot.value as Map);
    for (final entry in data.entries) {
      final noticeMap = Map<String, dynamic>.from(entry.value as Map);
      noticeMap['id'] = entry.key as String;
      notices.add(Notice.fromMap(noticeMap));
    }
    notices.sort((a, b) => b.createdAt.compareTo(a.createdAt));

    await _localDb.insertNotices(notices);
    return notices;
  }

  Future<void> _syncNoticesFromCloud({String? category}) async {
    try {
      await _fetchAndCacheNotices(category: category);
    } catch (_) {
      // Sync errors are silent — local data is still served
    }
  }

  /// Creates a notice locally first (instant), then syncs to Firebase in background.
  Future<void> createNotice({
    required String title,
    required String body,
    required String category,
  }) async {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? 'unknown';
    final now = DateTime.now().millisecondsSinceEpoch;
    // Generate the Firebase key upfront so local and cloud use the same ID
    final newRef = _noticesRef().push();

    final notice = Notice(
      id: newRef.key!,
      title: title,
      body: body,
      category: category,
      createdAt: now,
      updatedAt: now,
      authorUid: uid,
    );

    // 1. Save locally first — this returns immediately
    await _localDb.insertNotice(notice);

    // 2. Push to Firebase in the background — caller doesn't wait for this
    unawaited(newRef.set(notice.toFirebaseMap()));
  }

  /// Updates a notice locally first, then syncs to Firebase in background.
  Future<void> updateNotice(Notice n) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final updated = n.copyWith(updatedAt: now);

    // 1. Update local cache immediately
    await _localDb.updateNotice(updated);

    // 2. Push to Firebase in the background
    unawaited(_noticesRef().child(n.id).update(updated.toFirebaseMap()));
  }

  /// Deletes a notice locally first, then removes from Firebase in background.
  Future<void> deleteNotice(String id) async {
    // 1. Remove from local cache immediately
    await _localDb.deleteNotice(id);

    // 2. Remove from Firebase in the background
    unawaited(_noticesRef().child(id).remove());
  }

  /// Marks a notice as read locally first, then syncs to Firebase in background.
  Future<void> markRead(String uid, String noticeId, bool read) async {
    await _localDb.markRead(uid, noticeId, read);
    unawaited(_db.child('userReads').child(uid).child(noticeId).set(read));
  }

  /// Checks read status — local first, syncs from cloud if online.
  Future<bool> isRead(String uid, String noticeId) async {
    final localRead = await _localDb.isRead(uid, noticeId);
    if (await _isOnline()) {
      try {
        final snap =
            await _db.child('userReads').child(uid).child(noticeId).get();
        final cloudRead = snap.exists ? (snap.value as bool? ?? false) : false;
        if (cloudRead != localRead) {
          await _localDb.markRead(uid, noticeId, cloudRead);
          return cloudRead;
        }
      } catch (_) {}
    }
    return localRead;
  }
}
