import 'package:material_ui/material_ui.dart';

import '../models/course_model.dart';
import '../models/notification_log_model.dart';
import '../models/task_model.dart';
import '../services/database_service.dart';
import '../services/notification_service.dart';

/// State management pengaturan aplikasi, izin notifikasi, tema, dan riwayat notifikasi.
class SettingsProvider extends ChangeNotifier {
  /// Membuat instance [SettingsProvider] dengan dependency yang dapat diinjeksi.
  SettingsProvider({
    DatabaseService? databaseService,
    NotificationService? notificationService,
  }) : _db = databaseService ?? DatabaseService.instance,
       _notifications = notificationService ?? NotificationService.instance;

  final DatabaseService _db;
  final NotificationService _notifications;

  ThemeMode _themeMode = ThemeMode.system;
  bool _taskRemindersEnabled = true;
  bool _courseRemindersEnabled = true;
  int _defaultCourseReminderMinutes = 15;
  NotificationPermissionStatus _permissionStatus =
      const NotificationPermissionStatus(
        notificationsGranted: false,
        exactAlarmGranted: false,
      );
  List<NotificationLogModel> _notificationLogs = <NotificationLogModel>[];
  int _pendingNotificationCount = 0;
  bool _isLoading = false;
  bool _isSendingTestNotification = false;

  /// Mode tema aplikasi (Sistem / Terang / Gelap).
  ThemeMode get themeMode => _themeMode;

  /// Status global pengingat tugas bertingkat.
  bool get taskRemindersEnabled => _taskRemindersEnabled;

  /// Status global pengingat jadwal kuliah sebelum kelas dimulai.
  bool get courseRemindersEnabled => _courseRemindersEnabled;

  /// Nilai default jeda pengingat saat menambah mata kuliah baru (menit).
  int get defaultCourseReminderMinutes => _defaultCourseReminderMinutes;

  /// Status izin notifikasi & exact alarm saat ini.
  NotificationPermissionStatus get permissionStatus => _permissionStatus;

  /// Daftar riwayat notifikasi lokal yang tersimpan di SQLite.
  List<NotificationLogModel> get notificationLogs =>
      List<NotificationLogModel>.unmodifiable(_notificationLogs);

  /// Jumlah notifikasi aktif yang sedang terjadwal di sistem operasi.
  int get pendingNotificationCount => _pendingNotificationCount;

  /// Nama zona waktu lokal yang digunakan [NotificationService].
  String get currentTimezoneName => _notifications.currentTimezoneName;

  /// Apakah sedang memuat pengaturan awal.
  bool get isLoading => _isLoading;

  /// Apakah sedang mengirim notifikasi uji.
  bool get isSendingTestNotification => _isSendingTestNotification;

  /// Memuat preferensi, status izin, serta riwayat notifikasi dari penyimpanan lokal.
  Future<void> loadSettings() async {
    _isLoading = true;
    notifyListeners();

    try {
      final Map<String, String> settings = await _db.getAllSettings();
      _themeMode = _parseThemeMode(settings[DatabaseService.settingThemeMode]);
      _taskRemindersEnabled =
          settings[DatabaseService.settingTaskRemindersEnabled] != 'false';
      _courseRemindersEnabled =
          settings[DatabaseService.settingCourseRemindersEnabled] != 'false';
      _defaultCourseReminderMinutes =
          int.tryParse(
            settings[DatabaseService.settingDefaultCourseReminderMinutes] ??
                '15',
          ) ??
          15;

      await _refreshNotificationState();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Memperbarui status izin, jumlah antrean OS, dan daftar riwayat notifikasi.
  Future<void> refreshNotificationState() async {
    await _refreshNotificationState();
    notifyListeners();
  }

  Future<void> _refreshNotificationState() async {
    _permissionStatus = await _notifications.getPermissionStatus();
    _notificationLogs = await _db.getNotificationLogs(limit: 80);
    final pending = await _notifications.getPendingNotifications();
    _pendingNotificationCount = pending.length;
  }

  /// Meminta izin notifikasi (Android 13+) dan exact alarm kepada pengguna.
  Future<NotificationPermissionStatus> requestPermissions() async {
    _permissionStatus = await _notifications.requestPermissions();
    notifyListeners();
    return _permissionStatus;
  }

  /// Membuka pengaturan notifikasi sistem operasi.
  Future<void> openSystemNotificationSettings() async {
    await _notifications.openNotificationSettings();
  }

  /// Mengubah mode tema aplikasi dan menyimpannya ke SQLite.
  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    notifyListeners();
    await _db.setSetting(DatabaseService.settingThemeMode, mode.name);
  }

  /// Mengaktifkan/menonaktifkan pengingat tugas secara global dan menyinkronkan jadwal.
  Future<void> setTaskRemindersEnabled(
    bool enabled, {
    required List<CourseModel> courses,
    required List<TaskModel> tasks,
  }) async {
    _taskRemindersEnabled = enabled;
    await _db.setSetting(
      DatabaseService.settingTaskRemindersEnabled,
      enabled.toString(),
    );

    if (!enabled) {
      for (final TaskModel task in tasks) {
        if (task.id != null) {
          await _notifications.cancelTaskReminders(task.id!);
        }
      }
    } else {
      await _notifications.rescheduleAll(courses: courses, tasks: tasks);
    }

    await _refreshNotificationState();
    notifyListeners();
  }

  /// Mengaktifkan/menonaktifkan pengingat jadwal kuliah secara global dan menyinkronkan jadwal.
  Future<void> setCourseRemindersEnabled(
    bool enabled, {
    required List<CourseModel> courses,
    required List<TaskModel> tasks,
  }) async {
    _courseRemindersEnabled = enabled;
    await _db.setSetting(
      DatabaseService.settingCourseRemindersEnabled,
      enabled.toString(),
    );

    if (!enabled) {
      for (final CourseModel course in courses) {
        if (course.id != null) {
          await _notifications.cancelCourseReminder(course.id!);
        }
      }
    } else {
      await _notifications.rescheduleAll(courses: courses, tasks: tasks);
    }

    await _refreshNotificationState();
    notifyListeners();
  }

  /// Mengubah nilai default pengingat sebelum jam masuk kelas.
  Future<void> setDefaultCourseReminderMinutes(int minutes) async {
    _defaultCourseReminderMinutes = minutes;
    notifyListeners();
    await _db.setSetting(
      DatabaseService.settingDefaultCourseReminderMinutes,
      minutes.toString(),
    );
  }

  /// Mengirim notifikasi uji dan memperbarui daftar riwayat notifikasi.
  Future<bool> sendTestNotification() async {
    _isSendingTestNotification = true;
    notifyListeners();

    try {
      final bool sent = await _notifications.showTestNotification();
      await _refreshNotificationState();
      return sent;
    } finally {
      _isSendingTestNotification = false;
      notifyListeners();
    }
  }

  /// Menghapus seluruh riwayat log notifikasi dari database lokal.
  Future<void> clearNotificationLogs() async {
    await _db.clearNotificationLogs();
    _notificationLogs = <NotificationLogModel>[];
    notifyListeners();
  }

  /// Menghapus seluruh data aplikasi (jadwal, tugas, dan riwayat) serta membatalkan semua notifikasi.
  Future<void> clearAllAppData({
    required Future<void> Function() onReload,
  }) async {
    await _notifications.cancelAllNotifications();
    await _db.clearAllData();
    await onReload();
    await _refreshNotificationState();
    notifyListeners();
  }

  ThemeMode _parseThemeMode(String? raw) {
    switch (raw) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }
}
