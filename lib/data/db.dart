// SQLite schema and low-level access (sqflite).
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

const tableNames = [
  'profile',
  'locations',
  'members',
  'plans',
  'subscriptions',
  'payments',
  'attendance',
  'enquiries',
  'expenses',
  'trainers',
  'pt_packages',
  'body_progress',
];

const _schema = <String>[
  '''CREATE TABLE profile(id INTEGER PRIMARY KEY, name TEXT, ownerName TEXT, phone TEXT,
     email TEXT, logoPath TEXT, currency TEXT, dueTemplate TEXT, expiryTemplate TEXT,
     birthdayTemplate TEXT, welcomeTemplate TEXT)''',
  '''CREATE TABLE locations(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL,
     address TEXT, phone TEXT, createdAt INTEGER)''',
  '''CREATE TABLE members(id INTEGER PRIMARY KEY AUTOINCREMENT, memberCode TEXT,
     locationId INTEGER, name TEXT NOT NULL, phone TEXT, altPhone TEXT, email TEXT,
     address TEXT, gender TEXT, dob INTEGER, joinDate INTEGER, emergencyName TEXT,
     emergencyPhone TEXT, healthNotes TEXT, photoPath TEXT, active INTEGER DEFAULT 1)''',
  '''CREATE TABLE plans(id INTEGER PRIMARY KEY AUTOINCREMENT, locationId INTEGER,
     name TEXT, durationDays INTEGER, price REAL, archived INTEGER DEFAULT 0)''',
  '''CREATE TABLE subscriptions(id INTEGER PRIMARY KEY AUTOINCREMENT, memberId INTEGER,
     locationId INTEGER, planId INTEGER, planName TEXT, startDate INTEGER, endDate INTEGER,
     amount REAL, discount REAL, admissionFee REAL, status TEXT, frozenOn INTEGER)''',
  '''CREATE TABLE payments(id INTEGER PRIMARY KEY AUTOINCREMENT, subscriptionId INTEGER,
     memberId INTEGER, locationId INTEGER, amount REAL, date INTEGER, mode TEXT,
     receiptNo TEXT, note TEXT)''',
  '''CREATE TABLE attendance(id INTEGER PRIMARY KEY AUTOINCREMENT, memberId INTEGER,
     locationId INTEGER, timestamp INTEGER)''',
  '''CREATE TABLE enquiries(id INTEGER PRIMARY KEY AUTOINCREMENT, locationId INTEGER,
     name TEXT, phone TEXT, source TEXT, interest TEXT, status TEXT, followUpDate INTEGER,
     trialDateTime INTEGER, notes TEXT, createdAt INTEGER)''',
  '''CREATE TABLE expenses(id INTEGER PRIMARY KEY AUTOINCREMENT, locationId INTEGER,
     category TEXT, amount REAL, date INTEGER, mode TEXT, note TEXT)''',
  '''CREATE TABLE trainers(id INTEGER PRIMARY KEY AUTOINCREMENT, locationId INTEGER,
     name TEXT, phone TEXT, specialty TEXT)''',
  '''CREATE TABLE pt_packages(id INTEGER PRIMARY KEY AUTOINCREMENT, memberId INTEGER,
     trainerId INTEGER, sessionsTotal INTEGER, sessionsUsed INTEGER, price REAL,
     startDate INTEGER, endDate INTEGER)''',
  '''CREATE TABLE body_progress(id INTEGER PRIMARY KEY AUTOINCREMENT, memberId INTEGER,
     date INTEGER, weightKg REAL, heightCm REAL, bodyFat REAL, note TEXT)''',
  'CREATE INDEX idx_sub_member ON subscriptions(memberId)',
  'CREATE INDEX idx_pay_member ON payments(memberId)',
  'CREATE INDEX idx_att_member ON attendance(memberId)',
];

class AppDb {
  AppDb._(this.db);
  final Database db;

  static Future<AppDb> open() async {
    final dir = await getDatabasesPath();
    final db = await openDatabase(
      p.join(dir, 'gymnexus_v2.db'),
      version: 1,
      onCreate: (d, v) async {
        for (final s in _schema) {
          await d.execute(s);
        }
      },
    );
    return AppDb._(db);
  }

  Future<List<Map<String, Object?>>> all(String table) => db.query(table);

  Future<int> insert(String table, Map<String, Object?> row) {
    final r = Map<String, Object?>.from(row);
    if (r['id'] == null) r.remove('id');
    return db.insert(table, r, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> update(String table, Map<String, Object?> row) =>
      db.update(table, row, where: 'id = ?', whereArgs: [row['id']]);

  Future<void> delete(String table, int id) =>
      db.delete(table, where: 'id = ?', whereArgs: [id]);

  Future<void> deleteWhere(String table, String where, List<Object?> args) =>
      db.delete(table, where: where, whereArgs: args);

  /// Replaces every table with [data] (table -> rows) in one transaction.
  Future<void> replaceAll(Map<String, List<Map<String, Object?>>> data) async {
    await db.transaction((txn) async {
      for (final t in tableNames) {
        await txn.delete(t);
        for (final row in data[t] ?? const <Map<String, Object?>>[]) {
          await txn.insert(t, row, conflictAlgorithm: ConflictAlgorithm.replace);
        }
      }
    });
  }

  Future<Map<String, List<Map<String, Object?>>>> dumpAll() async {
    final out = <String, List<Map<String, Object?>>>{};
    for (final t in tableNames) {
      out[t] = await db.query(t);
    }
    return out;
  }
}
