import 'package:firebase_database/firebase_database.dart';

class Notice {
  final String id;
  final String title;
  final String body;
  final String category;
  final int createdAt;
  final int updatedAt;
  final String authorUid;

  Notice({
    required this.id,
    required this.title,
    required this.body,
    required this.category,
    required this.createdAt,
    required this.updatedAt,
    required this.authorUid,
  });

  /// Full map including [id] — used for local SQLite storage.
  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'body': body,
        'category': category,
        'createdAt': createdAt,
        'updatedAt': updatedAt,
        'authorUid': authorUid,
      };

  /// Map without [id] — used when writing to Firebase (key is stored separately).
  Map<String, dynamic> toFirebaseMap() => {
        'title': title,
        'body': body,
        'category': category,
        'createdAt': createdAt,
        'updatedAt': updatedAt,
        'authorUid': authorUid,
      };

  factory Notice.fromSnapshot(DataSnapshot snap) {
    final val = Map<String, dynamic>.from(snap.value as Map);
    return Notice(
      id: snap.key ?? '',
      title: val['title'] ?? '',
      body: val['body'] ?? '',
      category: val['category'] ?? 'Academics',
      createdAt: (val['createdAt'] ?? 0) as int,
      updatedAt: (val['updatedAt'] ?? 0) as int,
      authorUid: val['authorUid'] ?? '',
    );
  }

  factory Notice.fromMap(Map<String, dynamic> map) {
    return Notice(
      id: map['id'] ?? '',
      title: map['title'] ?? '',
      body: map['body'] ?? '',
      category: map['category'] ?? 'Academics',
      createdAt: (map['createdAt'] ?? 0) as int,
      updatedAt: (map['updatedAt'] ?? 0) as int,
      authorUid: map['authorUid'] ?? '',
    );
  }

  Notice copyWith({
    String? id,
    String? title,
    String? body,
    String? category,
    int? createdAt,
    int? updatedAt,
    String? authorUid,
  }) {
    return Notice(
      id: id ?? this.id,
      title: title ?? this.title,
      body: body ?? this.body,
      category: category ?? this.category,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      authorUid: authorUid ?? this.authorUid,
    );
  }
}
