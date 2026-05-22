import 'dart:async';
import 'package:firebase_database/firebase_database.dart';
import 'database_helper.dart';

/// Handles likes, reactions, and favourites.
/// Follows the same offline-first pattern as NoticeService:
/// local DB is updated immediately, Firebase syncs in the background.
class EngagementService {
  final DatabaseReference _db = FirebaseDatabase.instanceFor(
    app: FirebaseDatabase.instance.app,
    databaseURL: 'https://mubs-noticeboard-default-rtdb.firebaseio.com',
  ).ref();
  final DatabaseHelper _localDb = DatabaseHelper();

  // ── Likes ─────────────────────────────────────────────────────────────────

  Future<bool> isLiked(String uid, String noticeId) =>
      _localDb.isLiked(uid, noticeId);

  Future<int> getLikeCount(String noticeId) =>
      _localDb.getLikeCount(noticeId);

  Future<bool> toggleLike(String uid, String noticeId) async {
    final current = await _localDb.isLiked(uid, noticeId);
    final newValue = !current;
    await _localDb.setLike(uid, noticeId, newValue);
    // Sync to Firebase in background
    unawaited(_syncLike(uid, noticeId, newValue));
    return newValue;
  }

  Future<void> _syncLike(
      String uid, String noticeId, bool liked) async {
    try {
      final ref = _db.child('likes').child(noticeId).child(uid);
      if (liked) {
        await ref.set(true);
      } else {
        await ref.remove();
      }
    } catch (_) {}
  }

  // ── Reactions ─────────────────────────────────────────────────────────────

  /// Available reactions with their emoji
  static const List<String> reactions = ['👍', '❤️', '😮', '😢', '😡'];

  Future<String?> getUserReaction(String uid, String noticeId) =>
      _localDb.getUserReaction(uid, noticeId);

  Future<Map<String, int>> getReactionCounts(String noticeId) =>
      _localDb.getReactionCounts(noticeId);

  /// Sets or clears a reaction. If [reaction] equals the current one, it's removed (toggle).
  Future<String?> setReaction(
      String uid, String noticeId, String reaction) async {
    final current = await _localDb.getUserReaction(uid, noticeId);
    final newReaction = current == reaction ? null : reaction;
    await _localDb.setReaction(uid, noticeId, newReaction);
    unawaited(_syncReaction(uid, noticeId, newReaction));
    return newReaction;
  }

  Future<void> _syncReaction(
      String uid, String noticeId, String? reaction) async {
    try {
      final ref = _db.child('reactions').child(noticeId).child(uid);
      if (reaction != null) {
        await ref.set(reaction);
      } else {
        await ref.remove();
      }
    } catch (_) {}
  }

  // ── Favourites ────────────────────────────────────────────────────────────

  Future<bool> isFavourite(String uid, String noticeId) =>
      _localDb.isFavourite(uid, noticeId);

  Future<List<String>> getFavouriteIds(String uid) =>
      _localDb.getFavouriteIds(uid);

  Future<bool> toggleFavourite(String uid, String noticeId) async {
    final current = await _localDb.isFavourite(uid, noticeId);
    final newValue = !current;
    await _localDb.setFavourite(uid, noticeId, newValue);
    unawaited(_syncFavourite(uid, noticeId, newValue));
    return newValue;
  }

  Future<void> _syncFavourite(
      String uid, String noticeId, bool fav) async {
    try {
      final ref = _db.child('favourites').child(uid).child(noticeId);
      if (fav) {
        await ref.set(true);
      } else {
        await ref.remove();
      }
    } catch (_) {}
  }
}
