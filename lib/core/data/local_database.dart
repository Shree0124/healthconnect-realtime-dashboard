import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/health_data.dart';

class LocalDatabase {
  static const String _dbName = 'health_dashboard.db';
  static const int _dbVersion = 1;
  static Database? _db;

  static const String _stepsRawTable = 'steps_raw';
  static const String _hrRawTable = 'hr_raw';
  static const String _aggHourlyTable = 'agg_hourly';
  static const String _aggDailyTable = 'agg_daily';
  static const String _kvTable = 'kv';

  Future<Database> get database async {
    _db ??= await _initDb();
    return _db!;
  }

  Future<Database> _initDb() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, _dbName);
    return openDatabase(
      path,
      version: _dbVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE $_stepsRawTable (
        id TEXT PRIMARY KEY,
        ts INTEGER NOT NULL,
        count INTEGER NOT NULL
      )
    ''');
    await db.execute(
        'CREATE INDEX idx_steps_ts ON $_stepsRawTable(ts)');

    await db.execute('''
      CREATE TABLE $_hrRawTable (
        id TEXT PRIMARY KEY,
        ts INTEGER NOT NULL,
        bpm INTEGER NOT NULL
      )
    ''');
    await db.execute('CREATE INDEX idx_hr_ts ON $_hrRawTable(ts)');

    await db.execute('''
      CREATE TABLE $_aggHourlyTable (
        date TEXT NOT NULL,
        hour INTEGER NOT NULL,
        steps INTEGER DEFAULT 0,
        hr_avg INTEGER DEFAULT 0,
        hr_p95 INTEGER DEFAULT 0,
        PRIMARY KEY (date, hour)
      )
    ''');

    await db.execute('''
      CREATE TABLE $_aggDailyTable (
        date TEXT PRIMARY KEY,
        steps INTEGER DEFAULT 0,
        zone2_mins INTEGER DEFAULT 0,
        active_mins INTEGER DEFAULT 0,
        hit_target INTEGER DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE $_kvTable (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');
  }

  Future<void> _onUpgrade(Database db, int oldV, int newV) async {
 
  }

 
  Future<void> insertStepsBatch(List<StepsRecord> records) async {
    final db = await database;
    final batch = db.batch();
    for (final r in records) {
      batch.insert(
        _stepsRawTable,
        {'id': r.id, 'ts': r.endTime.millisecondsSinceEpoch, 'count': r.count},
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
    await batch.commit(noResult: true);
  }

  Future<int> getTotalStepsToday() async {
    final db = await database;
    final now = DateTime.now();
    final startOfDay = DateTime(now.year, now.month, now.day);
    final result = await db.rawQuery(
      'SELECT COALESCE(SUM(count), 0) as total FROM $_stepsRawTable WHERE ts >= ?',
      [startOfDay.millisecondsSinceEpoch],
    );
    return (result.first['total'] as num?)?.toInt() ?? 0;
  }

  Future<List<ChartDataPoint>> getStepsLastNMinutes(int minutes) async {
    final db = await database;
    final cutoff =
        DateTime.now().subtract(Duration(minutes: minutes)).millisecondsSinceEpoch;
    final rows = await db.rawQuery(
      'SELECT ts, count FROM $_stepsRawTable WHERE ts >= ? ORDER BY ts ASC',
      [cutoff],
    );
    return rows
        .map((r) => ChartDataPoint(
              time: DateTime.fromMillisecondsSinceEpoch(r['ts'] as int),
              value: (r['count'] as num).toDouble(),
            ))
        .toList();
  }

  // --- Heart Rate ---
  Future<void> insertHeartRateBatch(List<HeartRateRecord> records) async {
    final db = await database;
    final batch = db.batch();
    for (final r in records) {
      batch.insert(
        _hrRawTable,
        {
          'id': r.id,
          'ts': r.timestamp.millisecondsSinceEpoch,
          'bpm': r.bpm
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
    await batch.commit(noResult: true);
  }

  Future<HeartRateRecord?> getLatestHeartRate() async {
    final db = await database;
    final rows = await db.query(
      _hrRawTable,
      orderBy: 'ts DESC',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final row = rows.first;
    return HeartRateRecord(
      id: row['id'] as String,
      timestamp:
          DateTime.fromMillisecondsSinceEpoch(row['ts'] as int),
      bpm: row['bpm'] as int,
    );
  }

  Future<List<ChartDataPoint>> getHeartRateLastNMinutes(int minutes) async {
    final db = await database;
    final cutoff =
        DateTime.now().subtract(Duration(minutes: minutes)).millisecondsSinceEpoch;
    final rows = await db.rawQuery(
      'SELECT ts, bpm FROM $_hrRawTable WHERE ts >= ? ORDER BY ts ASC',
      [cutoff],
    );
    return rows
        .map((r) => ChartDataPoint(
              time: DateTime.fromMillisecondsSinceEpoch(r['ts'] as int),
              value: (r['bpm'] as num).toDouble(),
            ))
        .toList();
  }

  // --- KV Store (for Changes token etc.) ---
  Future<void> kvSet(String key, String value) async {
    final db = await database;
    await db.insert(
      _kvTable,
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<String?> kvGet(String key) async {
    final db = await database;
    final rows = await db.query(_kvTable,
        where: 'key = ?', whereArgs: [key], limit: 1);
    if (rows.isEmpty) return null;
    return rows.first['value'] as String?;
  }

  // --- Retention Cleanup (7 days raw, 30 days agg) ---
  Future<void> runRetentionCleanup() async {
    final db = await database;
    final sevenDaysAgo = DateTime.now()
        .subtract(const Duration(days: 7))
        .millisecondsSinceEpoch;
    final thirtyDaysAgo =
        DateTime.now().subtract(const Duration(days: 30));
    final thirtyDateStr =
        '${thirtyDaysAgo.year}-${thirtyDaysAgo.month.toString().padLeft(2, '0')}-${thirtyDaysAgo.day.toString().padLeft(2, '0')}';

    await db.delete(_stepsRawTable,
        where: 'ts < ?', whereArgs: [sevenDaysAgo]);
    await db.delete(_hrRawTable,
        where: 'ts < ?', whereArgs: [sevenDaysAgo]);
    await db.delete(_aggHourlyTable,
        where: 'date < ?', whereArgs: [thirtyDateStr]);
    await db.delete(_aggDailyTable,
        where: 'date < ?', whereArgs: [thirtyDateStr]);
  }

  // --- Seed synthetic data for tests ---
  Future<void> seedTestData() async {
    final db = await database;
    final now = DateTime.now();
    final batch = db.batch();

    // Insert 60 minutes of synthetic steps data
    for (int i = 0; i < 60; i++) {
      final ts = now.subtract(Duration(minutes: 60 - i));
      final id = 'seed_step_$i';
      batch.insert(
        _stepsRawTable,
        {
          'id': id,
          'ts': ts.millisecondsSinceEpoch,
          'count': 50 + (i % 20) * 10,
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }

    // Insert 60 minutes of synthetic HR data
    for (int i = 0; i < 120; i++) {
      final ts = now.subtract(Duration(minutes: 60 - i ~/ 2));
      final id = 'seed_hr_$i';
      batch.insert(
        _hrRawTable,
        {
          'id': id,
          'ts': ts.millisecondsSinceEpoch,
          'bpm': 65 + (i % 30),
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }

    await batch.commit(noResult: true);
  }

  Future<void> clearAll() async {
    final db = await database;
    await db.delete(_stepsRawTable);
    await db.delete(_hrRawTable);
    await db.delete(_aggHourlyTable);
    await db.delete(_aggDailyTable);
  }
}
