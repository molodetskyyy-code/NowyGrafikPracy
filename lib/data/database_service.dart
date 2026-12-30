import 'package:sqflite_common/sqlite_api.dart'
    show ConflictAlgorithm, Database, OpenDatabaseOptions;
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

import '../models/app_models.dart';

class DatabaseService {
  DatabaseService._();
  static final DatabaseService instance = DatabaseService._();

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    await initialize();
    return _db!;
  }

  Future<void> initialize() async {
    if (_db != null) return;
    _db = await databaseFactoryFfiWeb.openDatabase(
      'grafik_pracy_web.db',
      options: OpenDatabaseOptions(
        version: 2,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE employees(
              id INTEGER PRIMARY KEY,
              name TEXT NOT NULL,
              hourly_rate REAL NOT NULL,
              color_value INTEGER NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE shifts(
              employee_id INTEGER NOT NULL,
              date TEXT NOT NULL,
              start_minutes INTEGER NOT NULL,
              end_minutes INTEGER NOT NULL,
              break_minutes INTEGER NOT NULL DEFAULT 0,
              kind TEXT NOT NULL,
              note TEXT NOT NULL DEFAULT '',
              note_priority TEXT NOT NULL DEFAULT 'none',
              PRIMARY KEY(employee_id, date)
            )
          ''');
          await db.execute('''
            CREATE TABLE settings(
              key TEXT PRIMARY KEY,
              value TEXT NOT NULL
            )
          ''');

          final defaults = [
            Employee(id: 1, name: 'Pracownik 1', hourlyRate: 0, colorValue: 0xFFFCE7F3),
            Employee(id: 2, name: 'Pracownik 2', hourlyRate: 0, colorValue: 0xFFDBEAFE),
            Employee(id: 3, name: 'Pracownik 3', hourlyRate: 0, colorValue: 0xFFD1FAE5),
          ];
          for (final employee in defaults) {
            await db.insert('employees', employee.toMap());
          }
          await db.insert('settings', {'key': 'language', 'value': 'pl'});
          await db.insert('settings', {'key': 'show_money', 'value': '1'});
        },
        onUpgrade: (db, oldVersion, newVersion) async {
          if (oldVersion < 2) {
            await db.execute(
              "ALTER TABLE shifts ADD COLUMN note_priority TEXT NOT NULL DEFAULT 'none'",
            );
          }
        },
      ),
    );
  }

  Future<List<Employee>> getEmployees() async {
    final db = await database;
    final rows = await db.query('employees', orderBy: 'id');
    return rows.map(Employee.fromMap).toList();
  }

  Future<void> updateEmployee(Employee employee) async {
    final db = await database;
    await db.update(
      'employees',
      employee.toMap(),
      where: 'id = ?',
      whereArgs: [employee.id],
    );
  }

  Future<List<WorkShift>> getShiftsBetween(DateTime from, DateTime to) async {
    final db = await database;
    final rows = await db.query(
      'shifts',
      where: 'date >= ? AND date <= ?',
      whereArgs: [formatIsoDate(from), formatIsoDate(to)],
      orderBy: 'date, employee_id',
    );
    return rows.map(WorkShift.fromMap).toList();
  }

  Future<List<WorkShift>> getAllShifts() async {
    final db = await database;
    final rows = await db.query('shifts', orderBy: 'date, employee_id');
    return rows.map(WorkShift.fromMap).toList();
  }

  Future<void> upsertShift(WorkShift shift) async {
    final db = await database;
    await db.insert(
      'shifts',
      shift.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> upsertSelectedShifts(
    Iterable<WorkShift> shifts, {
    required bool updateNotes,
  }) async {
    final db = await database;
    final batch = db.batch();
    for (final shift in shifts) {
      if (updateNotes) {
        batch.insert(
          'shifts',
          shift.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      } else {
        batch.rawInsert(
          '''
          INSERT INTO shifts (
            employee_id, date, start_minutes, end_minutes, break_minutes, kind
          ) VALUES (?, ?, ?, ?, ?, ?)
          ON CONFLICT (employee_id, date) DO UPDATE SET
            start_minutes = excluded.start_minutes,
            end_minutes = excluded.end_minutes,
            break_minutes = excluded.break_minutes,
            kind = excluded.kind
          ''',
          [
            shift.employeeId,
            formatIsoDate(shift.date),
            shift.startMinutes,
            shift.endMinutes,
            shift.breakMinutes,
            shift.kind.name,
          ],
        );
      }
    }
    await batch.commit(noResult: true);
  }

  Future<void> deleteShift(int employeeId, DateTime date) async {
    final db = await database;
    await db.delete(
      'shifts',
      where: 'employee_id = ? AND date = ?',
      whereArgs: [employeeId, formatIsoDate(date)],
    );
  }

  Future<void> deleteSelectedShifts(Iterable<ShiftSlot> slots) async {
    final db = await database;
    final batch = db.batch();
    for (final slot in slots) {
      batch.delete(
        'shifts',
        where: 'employee_id = ? AND date = ?',
        whereArgs: [slot.employeeId, formatIsoDate(slot.date)],
      );
    }
    await batch.commit(noResult: true);
  }

  Future<void> deleteShiftsForMonth(DateTime month) async {
    final db = await database;
    final first = DateTime(month.year, month.month, 1);
    final last = DateTime(month.year, month.month + 1, 0);
    await db.delete(
      'shifts',
      where: 'date >= ? AND date <= ?',
      whereArgs: [formatIsoDate(first), formatIsoDate(last)],
    );
  }

  Future<void> deleteAllShifts() async {
    final db = await database;
    await db.delete('shifts');
  }

  Future<String?> getSetting(String key) async {
    final db = await database;
    final rows = await db.query(
      'settings',
      columns: ['value'],
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['value'] as String;
  }

  Future<void> setSetting(String key, String value) async {
    final db = await database;
    await db.insert(
      'settings',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}
