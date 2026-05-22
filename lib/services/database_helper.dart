import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/notice.dart';

class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  factory DatabaseHelper() => _instance;
  DatabaseHelper._internal();

  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'noticeboard.db');
    return await openDatabase(
      path,
      version: 2, // bumped for new engagement tables
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE notices (
        id TEXT PRIMARY KEY,
        title TEXT,
        body TEXT,
        category TEXT,
        createdAt INTEGER,
        updatedAt INTEGER,
        authorUid TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE user_reads (
        uid TEXT,
        noticeId TEXT,
        isRead INTEGER,
        PRIMARY KEY (uid, noticeId)
      )
    ''');
    await _createEngagementTables(db);
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await _createEngagementTables(db);
    }
  }

  Future<void> _createEngagementTables(Database db) async {
    // Likes: one row per user per notice
    await db.execute('''
      CREATE TABLE IF NOT EXISTS user_likes (
        uid TEXT,
        noticeId TEXT,
        PRIMARY KEY (uid, noticeId)
      )
    ''');
    // Reactions: one reaction type per user per notice
    await db.execute('''
      CREATE TABLE IF NOT EXISTS user_reactions (
        uid TEXT,
        noticeId TEXT,
        reaction TEXT,
        PRIMARY KEY (uid, noticeId)
      )
    ''');
    // Favourites: one row per user per notice
    await db.execute('''
      CREATE TABLE IF NOT EXISTS user_favourites (
        uid TEXT,
        noticeId TEXT,
        PRIMARY KEY (uid, noticeId)
      )
    ''');
  }

  // ── Notices ──────────────────────────────────────────────────────────────

  Future<void> insertNotice(Notice notice) async {
    final db = await database;
    await db.insert('notices', notice.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> insertNotices(List<Notice> notices) async {
    final db = await database;
    final batch = db.batch();
    for (final n in notices) {
      batch.insert('notices', n.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await batch.commit(noResult: true);
  }

  Future<List<Notice>> getNotices({String? category}) async {
    final db = await database;
    final maps = category == null || category == 'All'
        ? await db.query('notices', orderBy: 'createdAt DESC')
        : await db.query('notices',
            where: 'category = ?',
            whereArgs: [category],
            orderBy: 'createdAt DESC');
    return maps.map((m) => Notice.fromMap(m)).toList();
  }

  Future<void> updateNotice(Notice notice) async {
    final db = await database;
    await db.update('notices', notice.toMap(),
        where: 'id = ?', whereArgs: [notice.id]);
  }

  Future<void> deleteNotice(String id) async {
    final db = await database;
    await db.delete('notices', where: 'id = ?', whereArgs: [id]);
  }

  // ── Reads ─────────────────────────────────────────────────────────────────

  Future<void> markRead(String uid, String noticeId, bool read) async {
    final db = await database;
    await db.insert('user_reads',
        {'uid': uid, 'noticeId': noticeId, 'isRead': read ? 1 : 0},
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<bool> isRead(String uid, String noticeId) async {
    final db = await database;
    final rows = await db.query('user_reads',
        where: 'uid = ? AND noticeId = ?', whereArgs: [uid, noticeId]);
    return rows.isNotEmpty && rows.first['isRead'] == 1;
  }

  /// Returns count of notices that exist in the notices table but have no
  /// read entry for this user (i.e. unread).
  Future<int> getUnreadCount(String uid) async {
    final db = await database;
    final result = await db.rawQuery('''
      SELECT COUNT(*) as count FROM notices
      WHERE id NOT IN (
        SELECT noticeId FROM user_reads WHERE uid = ? AND isRead = 1
      )
    ''', [uid]);
    return (result.first['count'] as int?) ?? 0;
  }

  // ── Likes ─────────────────────────────────────────────────────────────────

  Future<void> setLike(String uid, String noticeId, bool liked) async {
    final db = await database;
    if (liked) {
      await db.insert('user_likes', {'uid': uid, 'noticeId': noticeId},
          conflictAlgorithm: ConflictAlgorithm.replace);
    } else {
      await db.delete('user_likes',
          where: 'uid = ? AND noticeId = ?', whereArgs: [uid, noticeId]);
    }
  }

  Future<bool> isLiked(String uid, String noticeId) async {
    final db = await database;
    final rows = await db.query('user_likes',
        where: 'uid = ? AND noticeId = ?', whereArgs: [uid, noticeId]);
    return rows.isNotEmpty;
  }

  Future<int> getLikeCount(String noticeId) async {
    final db = await database;
    final result = await db.rawQuery(
        'SELECT COUNT(*) as count FROM user_likes WHERE noticeId = ?',
        [noticeId]);
    return (result.first['count'] as int?) ?? 0;
  }

  // ── Reactions ─────────────────────────────────────────────────────────────

  Future<void> setReaction(
      String uid, String noticeId, String? reaction) async {
    final db = await database;
    if (reaction == null) {
      await db.delete('user_reactions',
          where: 'uid = ? AND noticeId = ?', whereArgs: [uid, noticeId]);
    } else {
      await db.insert('user_reactions',
          {'uid': uid, 'noticeId': noticeId, 'reaction': reaction},
          conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }

  Future<String?> getUserReaction(String uid, String noticeId) async {
    final db = await database;
    final rows = await db.query('user_reactions',
        where: 'uid = ? AND noticeId = ?', whereArgs: [uid, noticeId]);
    if (rows.isEmpty) return null;
    return rows.first['reaction'] as String?;
  }

  /// Returns a map of reaction → count for a notice.
  Future<Map<String, int>> getReactionCounts(String noticeId) async {
    final db = await database;
    final rows = await db.rawQuery(
        'SELECT reaction, COUNT(*) as count FROM user_reactions WHERE noticeId = ? GROUP BY reaction',
        [noticeId]);
    return {
      for (final r in rows) r['reaction'] as String: (r['count'] as int)
    };
  }

  // ── Favourites ────────────────────────────────────────────────────────────

  Future<void> setFavourite(
      String uid, String noticeId, bool fav) async {
    final db = await database;
    if (fav) {
      await db.insert('user_favourites', {'uid': uid, 'noticeId': noticeId},
          conflictAlgorithm: ConflictAlgorithm.replace);
    } else {
      await db.delete('user_favourites',
          where: 'uid = ? AND noticeId = ?', whereArgs: [uid, noticeId]);
    }
  }

  Future<bool> isFavourite(String uid, String noticeId) async {
    final db = await database;
    final rows = await db.query('user_favourites',
        where: 'uid = ? AND noticeId = ?', whereArgs: [uid, noticeId]);
    return rows.isNotEmpty;
  }

  Future<List<String>> getFavouriteIds(String uid) async {
    final db = await database;
    final rows = await db
        .query('user_favourites', where: 'uid = ?', whereArgs: [uid]);
    return rows.map((r) => r['noticeId'] as String).toList();
  }

  Future<void> clearAllNotices() async {
    final db = await database;
    await db.delete('notices');
  }
}
