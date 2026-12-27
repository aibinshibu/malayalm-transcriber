import 'package:sqflite/sqflite.dart';

import '../../domain/models/transcript_session.dart';

/// Local SQLite persistence service for sessions and transcript segments.
class DatabaseService {
  DatabaseService({required Database database}) : _db = database;

  final Database _db;

  static Future<DatabaseService> open(String rootDir) async {
    final db = await openDatabase(
      '$rootDir/app.db',
      version: 2,
      onCreate: (db, _) async {
        await db.execute(
          'CREATE TABLE sessions(id INTEGER PRIMARY KEY, title TEXT, wav TEXT, status TEXT, done REAL DEFAULT 0, total REAL DEFAULT 0)',
        );
        await db.execute(
          'CREATE TABLE segments(id INTEGER PRIMARY KEY, sid INTEGER, start REAL, end REAL, text TEXT)',
        );
        await db.execute(
          'CREATE INDEX idx_segments_sid_start ON segments(sid, start)',
        );
      },
      onUpgrade: (db, oldVersion, _) async {
        if (oldVersion < 2) {
          await db.execute(
            'CREATE INDEX IF NOT EXISTS idx_segments_sid_start ON segments(sid, start)',
          );
        }
      },
    );
    return DatabaseService(database: db);
  }

  Future<List<TranscriptSession>> listSessions() async {
    final rows = await _db.query('sessions', orderBy: 'id DESC');
    return rows.map(TranscriptSession.fromMap).toList();
  }

  Future<TranscriptSession?> getSession(int id) async {
    final rows = await _db.query(
      'sessions',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return TranscriptSession.fromMap(rows.first);
  }

  Future<int> insertSession({
    required String title,
    required String wavPath,
  }) {
    return _db.insert('sessions', {
      'title': title,
      'wav': wavPath,
      'status': SessionStatus.incomplete,
      'done': 0.0,
      'total': 0.0,
    });
  }

  Future<void> renameSession(int id, String newTitle) async {
    await _db.update(
      'sessions',
      {'title': newTitle},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> deleteSession(int id) async {
    await _db.transaction((txn) async {
      await txn.delete('segments', where: 'sid = ?', whereArgs: [id]);
      await txn.delete('sessions', where: 'id = ?', whereArgs: [id]);
    });
  }

  Future<void> appendSegmentAndProgress({
    required int sessionId,
    required double startSeconds,
    required double endSeconds,
    required double totalSeconds,
    required String text,
  }) async {
    await _db.transaction((txn) async {
      if (text.isNotEmpty) {
        await txn.insert('segments', {
          'sid': sessionId,
          'start': startSeconds,
          'end': endSeconds,
          'text': text,
        });
      }
      await txn.update(
        'sessions',
        {'done': endSeconds, 'total': totalSeconds},
        where: 'id = ?',
        whereArgs: [sessionId],
      );
    });
  }

  Future<void> markCompleted(int sessionId) async {
    await _db.update(
      'sessions',
      {'status': SessionStatus.completed},
      where: 'id = ?',
      whereArgs: [sessionId],
    );
  }

  Future<List<TranscriptSegment>> listSegments(int sessionId) async {
    final rows = await _db.query(
      'segments',
      where: 'sid = ?',
      whereArgs: [sessionId],
      orderBy: 'start ASC, id ASC',
    );
    return rows.map(TranscriptSegment.fromMap).toList();
  }
}
