import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/course_model.dart';
import '../models/notification_log_model.dart';
import '../models/task_model.dart';

/// Layanan penyimpanan SQLite lokal untuk jadwal kuliah, daftar tugas,
/// riwayat notifikasi, dan preferensi aplikasi TugasTrack.
class DatabaseService {
  DatabaseService._internal();

  /// Instance singleton [DatabaseService].
  static final DatabaseService instance = DatabaseService._internal();

  /// Factory constructor yang mengembalikan instance singleton.
  factory DatabaseService() => instance;

  static const String _databaseName = 'tugastrack.db';
  static const int _databaseVersion = 1;

  /// Nama tabel pada skema SQLite.
  static const String coursesTable = 'courses';
  static const String tasksTable = 'tasks';
  static const String notificationLogsTable = 'notification_logs';
  static const String settingsTable = 'app_settings';

  /// Kunci pengaturan yang disimpan secara offline.
  static const String settingTaskRemindersEnabled = 'task_reminders_enabled';
  static const String settingCourseRemindersEnabled =
      'course_reminders_enabled';
  static const String settingDefaultCourseReminderMinutes =
      'default_course_reminder_minutes';
  static const String settingThemeMode = 'theme_mode';

  Database? _database;
  Future<Database>? _openingDatabase;

  /// Mengembalikan instance database yang sudah diinisialisasi secara aman.
  Future<Database> get database async {
    if (_database != null) {
      return _database!;
    }
    _openingDatabase ??= _initDatabase();
    _database = await _openingDatabase!;
    _openingDatabase = null;
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final String databasesPath = await getDatabasesPath();
    final String path = p.join(databasesPath, _databaseName);

    return openDatabase(
      path,
      version: _databaseVersion,
      onConfigure: (Database db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _onCreate,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE $coursesTable (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        class_code TEXT NOT NULL,
        lecturer TEXT NOT NULL,
        room TEXT NOT NULL,
        day_of_week INTEGER NOT NULL,
        start_minutes INTEGER NOT NULL,
        end_minutes INTEGER NOT NULL,
        color_value INTEGER NOT NULL,
        reminder_enabled INTEGER NOT NULL DEFAULT 1,
        reminder_minutes_before INTEGER NOT NULL DEFAULT 15,
        created_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE INDEX idx_courses_day_time
      ON $coursesTable (day_of_week, start_minutes)
    ''');

    await db.execute('''
      CREATE TABLE $tasksTable (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        course_id INTEGER,
        title TEXT NOT NULL,
        description TEXT NOT NULL,
        category TEXT NOT NULL,
        deadline INTEGER NOT NULL,
        priority TEXT NOT NULL,
        is_completed INTEGER NOT NULL DEFAULT 0,
        completed_at INTEGER,
        created_at INTEGER NOT NULL,
        FOREIGN KEY (course_id) REFERENCES $coursesTable (id) ON DELETE SET NULL
      )
    ''');

    await db.execute('''
      CREATE INDEX idx_tasks_deadline_status
      ON $tasksTable (is_completed, deadline)
    ''');

    await db.execute('''
      CREATE TABLE $notificationLogsTable (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        notification_id INTEGER NOT NULL,
        ref_type TEXT NOT NULL,
        ref_id INTEGER,
        title TEXT NOT NULL,
        body TEXT NOT NULL,
        scheduled_at INTEGER NOT NULL,
        status TEXT NOT NULL,
        created_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE INDEX idx_notification_logs_ref
      ON $notificationLogsTable (ref_type, ref_id, scheduled_at)
    ''');

    await db.execute('''
      CREATE TABLE $settingsTable (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');
  }

  // ---------------------------------------------------------------------------
  // CRUD Jadwal Kuliah (Courses)
  // ---------------------------------------------------------------------------

  /// Menambahkan jadwal mata kuliah baru dan mengembalikan ID yang dibuat.
  Future<int> insertCourse(CourseModel course) async {
    final Database db = await database;
    return db.insert(
      coursesTable,
      course.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Mengambil seluruh jadwal kuliah diurutkan berdasarkan hari dan jam mulai.
  Future<List<CourseModel>> getAllCourses() async {
    final Database db = await database;
    final List<Map<String, dynamic>> rows = await db.query(
      coursesTable,
      orderBy: 'day_of_week ASC, start_minutes ASC',
    );
    return rows.map(CourseModel.fromMap).toList();
  }

  /// Mengambil jadwal kuliah pada hari tertentu (`1` = Senin .. `6` = Sabtu).
  Future<List<CourseModel>> getCoursesByDay(int dayOfWeek) async {
    final Database db = await database;
    final List<Map<String, dynamic>> rows = await db.query(
      coursesTable,
      where: 'day_of_week = ?',
      whereArgs: <Object?>[dayOfWeek],
      orderBy: 'start_minutes ASC',
    );
    return rows.map(CourseModel.fromMap).toList();
  }

  /// Mengambil detail satu jadwal kuliah berdasarkan [id].
  Future<CourseModel?> getCourseById(int id) async {
    final Database db = await database;
    final List<Map<String, dynamic>> rows = await db.query(
      coursesTable,
      where: 'id = ?',
      whereArgs: <Object?>[id],
      limit: 1,
    );
    if (rows.isEmpty) {
      return null;
    }
    return CourseModel.fromMap(rows.first);
  }

  /// Memperbarui data jadwal kuliah dan mengembalikan jumlah baris yang terubah.
  Future<int> updateCourse(CourseModel course) async {
    if (course.id == null) {
      throw ArgumentError('CourseModel.id tidak boleh null saat updateCourse.');
    }
    final Database db = await database;
    return db.update(
      coursesTable,
      course.toMap(),
      where: 'id = ?',
      whereArgs: <Object?>[course.id],
    );
  }

  /// Menghapus jadwal kuliah berdasarkan [id].
  Future<int> deleteCourse(int id) async {
    final Database db = await database;
    return db.delete(
      coursesTable,
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
  }

  // ---------------------------------------------------------------------------
  // CRUD Daftar Tugas & Prioritas (Tasks)
  // ---------------------------------------------------------------------------

  /// Menambahkan tugas baru dan mengembalikan ID yang dibuat.
  Future<int> insertTask(TaskModel task) async {
    final Database db = await database;
    return db.insert(
      tasksTable,
      task.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Mengambil seluruh tugas diurutkan berdasarkan status dan tenggat terdekat.
  Future<List<TaskModel>> getAllTasks() async {
    final Database db = await database;
    final List<Map<String, dynamic>> rows = await db.query(
      tasksTable,
      orderBy: 'is_completed ASC, deadline ASC',
    );
    return rows.map(TaskModel.fromMap).toList();
  }

  /// Mengambil daftar tugas yang terhubung ke mata kuliah [courseId].
  Future<List<TaskModel>> getTasksByCourse(int courseId) async {
    final Database db = await database;
    final List<Map<String, dynamic>> rows = await db.query(
      tasksTable,
      where: 'course_id = ?',
      whereArgs: <Object?>[courseId],
      orderBy: 'is_completed ASC, deadline ASC',
    );
    return rows.map(TaskModel.fromMap).toList();
  }

  /// Mengambil detail satu tugas berdasarkan [id].
  Future<TaskModel?> getTaskById(int id) async {
    final Database db = await database;
    final List<Map<String, dynamic>> rows = await db.query(
      tasksTable,
      where: 'id = ?',
      whereArgs: <Object?>[id],
      limit: 1,
    );
    if (rows.isEmpty) {
      return null;
    }
    return TaskModel.fromMap(rows.first);
  }

  /// Memperbarui data tugas dan mengembalikan jumlah baris yang terubah.
  Future<int> updateTask(TaskModel task) async {
    if (task.id == null) {
      throw ArgumentError('TaskModel.id tidak boleh null saat updateTask.');
    }
    final Database db = await database;
    return db.update(
      tasksTable,
      task.toMap(),
      where: 'id = ?',
      whereArgs: <Object?>[task.id],
    );
  }

  /// Mengubah status selesai/belum selesai dari suatu tugas.
  Future<int> toggleTaskCompletion(int id, bool isCompleted) async {
    final Database db = await database;
    return db.update(
      tasksTable,
      <String, Object?>{
        'is_completed': isCompleted ? 1 : 0,
        'completed_at': isCompleted
            ? DateTime.now().millisecondsSinceEpoch
            : null,
      },
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
  }

  /// Menghapus tugas berdasarkan [id].
  Future<int> deleteTask(int id) async {
    final Database db = await database;
    return db.delete(
      tasksTable,
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
  }

  // ---------------------------------------------------------------------------
  // Riwayat Notifikasi (Notification Logs)
  // ---------------------------------------------------------------------------

  /// Menyimpan entri log notifikasi baru.
  Future<int> insertNotificationLog(NotificationLogModel log) async {
    final Database db = await database;
    return db.insert(
      notificationLogsTable,
      log.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Mengambil riwayat notifikasi terbaru sekaligus menyinkronkan log tugas
  /// satu-kali yang waktunya sudah terlewati menjadi status `sent`.
  Future<List<NotificationLogModel>> getNotificationLogs({
    int limit = 100,
  }) async {
    final Database db = await database;
    final int nowMs = DateTime.now().millisecondsSinceEpoch;

    await db.update(
      notificationLogsTable,
      <String, Object?>{'status': NotificationLogStatus.sent.storageValue},
      where: 'status = ? AND ref_type = ? AND scheduled_at <= ?',
      whereArgs: <Object?>[
        NotificationLogStatus.scheduled.storageValue,
        NotificationRefType.task.storageValue,
        nowMs,
      ],
    );

    final List<Map<String, dynamic>> rows = await db.query(
      notificationLogsTable,
      orderBy: 'scheduled_at DESC, created_at DESC',
      limit: limit,
    );
    return rows.map(NotificationLogModel.fromMap).toList();
  }

  /// Menandai seluruh log terjadwal milik [refType] dan [refId] sebagai dibatalkan.
  Future<int> markNotificationLogsCancelled(
    NotificationRefType refType,
    int refId,
  ) async {
    final Database db = await database;
    return db.update(
      notificationLogsTable,
      <String, Object?>{
        'status': NotificationLogStatus.cancelled.storageValue,
      },
      where: 'ref_type = ? AND ref_id = ? AND status = ?',
      whereArgs: <Object?>[
        refType.storageValue,
        refId,
        NotificationLogStatus.scheduled.storageValue,
      ],
    );
  }

  /// Menandai seluruh log notifikasi yang masih berstatus `scheduled` sebagai dibatalkan.
  Future<int> markAllScheduledLogsCancelled() async {
    final Database db = await database;
    return db.update(
      notificationLogsTable,
      <String, Object?>{
        'status': NotificationLogStatus.cancelled.storageValue,
      },
      where: 'status = ?',
      whereArgs: <Object?>[NotificationLogStatus.scheduled.storageValue],
    );
  }

  /// Menghapus seluruh riwayat notifikasi.
  Future<int> clearNotificationLogs() async {
    final Database db = await database;
    return db.delete(notificationLogsTable);
  }

  // ---------------------------------------------------------------------------
  // Pengaturan Aplikasi (App Settings)
  // ---------------------------------------------------------------------------

  /// Membaca nilai pengaturan berdasarkan [key].
  Future<String?> getSetting(String key) async {
    final Database db = await database;
    final List<Map<String, dynamic>> rows = await db.query(
      settingsTable,
      where: 'key = ?',
      whereArgs: <Object?>[key],
      limit: 1,
    );
    if (rows.isEmpty) {
      return null;
    }
    return rows.first['value'] as String?;
  }

  /// Menyimpan atau memperbarui nilai pengaturan [key].
  Future<void> setSetting(String key, String value) async {
    final Database db = await database;
    await db.insert(
      settingsTable,
      <String, Object?>{'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Mengambil seluruh pasangan key-value pengaturan aplikasi.
  Future<Map<String, String>> getAllSettings() async {
    final Database db = await database;
    final List<Map<String, dynamic>> rows = await db.query(settingsTable);
    return <String, String>{
      for (final Map<String, dynamic> row in rows)
        row['key'] as String: row['value'] as String,
    };
  }

  /// Menghapus seluruh data di tabel mata kuliah, tugas, dan riwayat notifikasi.
  Future<void> clearAllData() async {
    final Database db = await database;
    await db.transaction((Transaction txn) async {
      await txn.delete(tasksTable);
      await txn.delete(coursesTable);
      await txn.delete(notificationLogsTable);
    });
  }

  /// Menutup koneksi database SQLite.
  Future<void> close() async {
    final Database? db = _database;
    _database = null;
    if (db != null && db.isOpen) {
      await db.close();
    }
  }
}
