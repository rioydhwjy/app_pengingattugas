import 'dart:async';
import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../models/course_model.dart';
import '../models/notification_log_model.dart';
import '../models/task_model.dart';
import 'database_service.dart';

/// Status perizinan notifikasi dan alarm presisi perangkat.
class NotificationPermissionStatus {
  /// Membuat instance [NotificationPermissionStatus].
  const NotificationPermissionStatus({
    required this.notificationsGranted,
    required this.exactAlarmGranted,
    this.isNotificationPermanentlyDenied = false,
  });

  /// Apakah izin menampilkan notifikasi (`POST_NOTIFICATIONS` / iOS Alert) aktif.
  final bool notificationsGranted;

  /// Apakah izin penjadwalan alarm presisi (`SCHEDULE_EXACT_ALARM`) aktif.
  final bool exactAlarmGranted;

  /// Apakah izin notifikasi ditolak permanen oleh pengguna sehingga perlu dibuka di Pengaturan.
  final bool isNotificationPermanentlyDenied;
}

/// Layanan penjadwalan Local Notification berbasis zona waktu perangkat,
/// lengkap dengan manajemen izin Android 13+ dan pencatatan riwayat ke SQLite.
class NotificationService {
  NotificationService._internal({DatabaseService? databaseService})
    : _db = databaseService ?? DatabaseService.instance;

  /// Instance singleton [NotificationService].
  static final NotificationService instance = NotificationService._internal();

  /// Factory constructor yang mengembalikan instance singleton.
  factory NotificationService() => instance;

  final DatabaseService _db;
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  final StreamController<String?> _tapController =
      StreamController<String?>.broadcast();

  bool _initialized = false;
  String _currentTimezoneName = 'Asia/Jakarta';

  // ID Channel Android
  static const String _urgentTaskChannelId = 'tugastrack_task_urgent';
  static const String _standardTaskChannelId = 'tugastrack_task_standard';
  static const String _courseChannelId = 'tugastrack_course_schedule';
  static const String _testChannelId = 'tugastrack_test_channel';

  static const int _maxTaskReminderSlots = 5;
  static const int testNotificationId = 999999;

  /// Nama zona waktu IANA aktif yang sedang digunakan penjadwalan.
  String get currentTimezoneName => _currentTimezoneName;

  /// Stream payload ketika pengguna mengetuk notifikasi.
  Stream<String?> get onNotificationTap => _tapController.stream;

  /// Menghasilkan ID deterministik untuk slot pengingat tugas tertentu.
  static int taskNotificationId(int taskId, int slotIndex) =>
      100000000 + (taskId * 10) + slotIndex;

  /// Menghasilkan ID deterministik untuk pengingat mingguan mata kuliah.
  static int courseNotificationId(int courseId) => 200000000 + courseId;

  bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  bool get _isDarwin =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS);

  bool get _supportsScheduledNotifications =>
      !kIsWeb && defaultTargetPlatform != TargetPlatform.linux;

  /// Menginisialisasi database zona waktu lokal, plugin notifikasi, dan channel Android.
  Future<void> init() async {
    if (_initialized) {
      return;
    }

    await _configureLocalTimezone();

    const AndroidInitializationSettings androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    const DarwinInitializationSettings darwinSettings =
        DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        );

    const LinuxInitializationSettings linuxSettings =
        LinuxInitializationSettings(defaultActionName: 'Buka TugasTrack');

    const WindowsInitializationSettings windowsSettings =
        WindowsInitializationSettings(
          appName: 'TugasTrack',
          appUserModelId: 'Com.TugasTrack.App',
          guid: 'a8d4f8f0-9c42-4d3b-8e6a-1f9a2b3c4d5e',
        );

    const InitializationSettings initializationSettings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
      macOS: darwinSettings,
      linux: linuxSettings,
      windows: windowsSettings,
    );

    await _plugin.initialize(
      settings: initializationSettings,
      onDidReceiveNotificationResponse: _handleNotificationResponse,
    );

    await _createAndroidNotificationChannels();
    _initialized = true;
  }

  Future<void> _configureLocalTimezone() async {
    tz_data.initializeTimeZones();
    try {
      final TimezoneInfo timezoneInfo =
          await FlutterTimezone.getLocalTimezone();
      final String identifier = timezoneInfo.identifier;
      tz.setLocalLocation(tz.getLocation(identifier));
      _currentTimezoneName = identifier;
    } catch (error) {
      debugPrint('Gagal membaca zona waktu perangkat, fallback WIB: $error');
      const String fallbackZone = 'Asia/Jakarta';
      try {
        tz.setLocalLocation(tz.getLocation(fallbackZone));
        _currentTimezoneName = fallbackZone;
      } catch (_) {
        tz.setLocalLocation(tz.UTC);
        _currentTimezoneName = 'UTC';
      }
    }
  }

  Future<void> _createAndroidNotificationChannels() async {
    if (!_isAndroid) {
      return;
    }
    final AndroidFlutterLocalNotificationsPlugin? androidPlugin = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (androidPlugin == null) {
      return;
    }

    const List<AndroidNotificationChannel> channels =
        <AndroidNotificationChannel>[
          AndroidNotificationChannel(
            _urgentTaskChannelId,
            'Tugas Prioritas Tinggi',
            description:
                'Pengingat bertingkat untuk tugas dengan prioritas Tinggi / Urgent.',
            importance: Importance.max,
            playSound: true,
            enableVibration: true,
            enableLights: true,
          ),
          AndroidNotificationChannel(
            _standardTaskChannelId,
            'Pengingat Tenggat Tugas',
            description:
                'Pengingat tenggat tugas dengan prioritas Sedang dan Rendah.',
            importance: Importance.high,
            playSound: true,
            enableVibration: true,
          ),
          AndroidNotificationChannel(
            _courseChannelId,
            'Jadwal Kuliah',
            description:
                'Pengingat otomatis sebelum jam perkuliahan dimulai.',
            importance: Importance.high,
            playSound: true,
            enableVibration: true,
          ),
          AndroidNotificationChannel(
            _testChannelId,
            'Uji Notifikasi',
            description:
                'Saluran verifikasi fungsi notifikasi lokal di perangkat.',
            importance: Importance.high,
            playSound: true,
            enableVibration: true,
          ),
        ];

    for (final AndroidNotificationChannel channel in channels) {
      await androidPlugin.createNotificationChannel(channel);
    }
  }

  void _handleNotificationResponse(NotificationResponse response) {
    if (!_tapController.isClosed) {
      _tapController.add(response.payload);
    }
  }

  /// Mengambil status izin notifikasi dan exact alarm saat ini.
  Future<NotificationPermissionStatus> getPermissionStatus() async {
    if (_isAndroid) {
      final AndroidFlutterLocalNotificationsPlugin? androidPlugin = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();

      final PermissionStatus notifPerm = await Permission.notification.status;
      final bool? enabledViaPlugin = await androidPlugin
          ?.areNotificationsEnabled();
      final bool notificationsGranted =
          notifPerm.isGranted || (enabledViaPlugin ?? false);

      final bool? exactViaPlugin = await androidPlugin
          ?.canScheduleExactNotifications();
      final PermissionStatus exactPerm =
          await Permission.scheduleExactAlarm.status;
      final bool exactAlarmGranted =
          (exactViaPlugin ?? false) || exactPerm.isGranted;

      return NotificationPermissionStatus(
        notificationsGranted: notificationsGranted,
        exactAlarmGranted: exactAlarmGranted,
        isNotificationPermanentlyDenied: notifPerm.isPermanentlyDenied,
      );
    }

    if (_isDarwin) {
      return const NotificationPermissionStatus(
        notificationsGranted: true,
        exactAlarmGranted: true,
      );
    }

    return const NotificationPermissionStatus(
      notificationsGranted: true,
      exactAlarmGranted: true,
    );
  }

  /// Meminta izin notifikasi runtime (Android 13+) serta izin exact alarm (Android 12-14+).
  Future<NotificationPermissionStatus> requestPermissions() async {
    await init();

    if (_isAndroid) {
      final AndroidFlutterLocalNotificationsPlugin? androidPlugin = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();

      PermissionStatus notifStatus = await Permission.notification.status;
      if (!notifStatus.isGranted) {
        notifStatus = await Permission.notification.request();
      }
      if (!notifStatus.isGranted) {
        await androidPlugin?.requestNotificationsPermission();
      }

      final bool? canExact = await androidPlugin
          ?.canScheduleExactNotifications();
      if (canExact != true) {
        final PermissionStatus exactStatus =
            await Permission.scheduleExactAlarm.status;
        if (!exactStatus.isGranted) {
          final PermissionStatus requested = await Permission
              .scheduleExactAlarm
              .request();
          if (!requested.isGranted) {
            await androidPlugin?.requestExactAlarmsPermission();
          }
        }
      }
      return getPermissionStatus();
    }

    if (defaultTargetPlatform == TargetPlatform.iOS) {
      final IOSFlutterLocalNotificationsPlugin? iosPlugin = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      final bool granted =
          await iosPlugin?.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          ) ??
          false;
      return NotificationPermissionStatus(
        notificationsGranted: granted,
        exactAlarmGranted: granted,
      );
    }

    if (defaultTargetPlatform == TargetPlatform.macOS) {
      final MacOSFlutterLocalNotificationsPlugin? macPlugin = _plugin
          .resolvePlatformSpecificImplementation<
            MacOSFlutterLocalNotificationsPlugin
          >();
      final bool granted =
          await macPlugin?.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          ) ??
          false;
      return NotificationPermissionStatus(
        notificationsGranted: granted,
        exactAlarmGranted: granted,
      );
    }

    return getPermissionStatus();
  }

  /// Membuka halaman pengaturan notifikasi sistem untuk aplikasi ini.
  Future<void> openNotificationSettings() async {
    if (_isAndroid) {
      final AndroidFlutterLocalNotificationsPlugin? androidPlugin = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      final bool opened =
          await androidPlugin?.openAppNotificationSettings() ?? false;
      if (!opened) {
        await openAppSettings();
      }
      return;
    }
    await openAppSettings();
  }

  Future<AndroidScheduleMode> _resolveAndroidScheduleMode() async {
    if (!_isAndroid) {
      return AndroidScheduleMode.exactAllowWhileIdle;
    }
    final AndroidFlutterLocalNotificationsPlugin? androidPlugin = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    final bool canExact =
        await androidPlugin?.canScheduleExactNotifications() ?? false;
    return canExact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
  }

  Future<bool> _isSettingEnabled(String key) async {
    final String? raw = await _db.getSetting(key);
    return raw != 'false';
  }

  /// Menjadwalkan notifikasi bertingkat untuk tugas berdasarkan [TaskPriority].
  ///
  /// Pengingat lama milik tugas yang sama dibatalkan terlebih dahulu agar tidak
  /// terjadi duplikasi saat tenggat waktu atau prioritas diperbarui.
  Future<void> scheduleTaskReminders(
    TaskModel task, {
    String? courseName,
  }) async {
    await init();
    if (task.id == null) {
      return;
    }

    await cancelTaskReminders(task.id!);

    if (task.isCompleted) {
      return;
    }
    if (!await _isSettingEnabled(DatabaseService.settingTaskRemindersEnabled)) {
      return;
    }

    final DateTime now = DateTime.now();
    final List<Duration> offsets = task.priority.reminderOffsets;
    final AndroidScheduleMode scheduleMode = await _resolveAndroidScheduleMode();
    final String courseLabel = (courseName != null && courseName.isNotEmpty)
        ? courseName
        : 'Tugas Kuliah';

    for (int i = 0; i < offsets.length && i < _maxTaskReminderSlots; i++) {
      final Duration offset = offsets[i];
      final DateTime triggerTime = task.deadline.subtract(offset);

      // Pastikan waktu jadwal masih di masa depan sesuai syarat plugin.
      if (!triggerTime.isAfter(now.add(const Duration(seconds: 5)))) {
        continue;
      }

      final int notificationId = taskNotificationId(task.id!, i);
      final String offsetLabel = _formatOffsetLabel(offset);
      final String title = _buildTaskNotificationTitle(task, offsetLabel);
      final String body =
          'Tenggat $offsetLabel lagi • $courseLabel (${task.category.label})';

      final NotificationDetails details = _buildTaskNotificationDetails(
        task: task,
        body: body,
      );

      final bool scheduled = await _scheduleZoned(
        id: notificationId,
        title: title,
        body: body,
        scheduledDateTime: triggerTime,
        details: details,
        androidScheduleMode: scheduleMode,
        payload: 'task:${task.id}',
      );

      if (scheduled) {
        await _db.insertNotificationLog(
          NotificationLogModel(
            notificationId: notificationId,
            refType: NotificationRefType.task,
            refId: task.id,
            title: title,
            body: body,
            scheduledAt: triggerTime,
            status: NotificationLogStatus.scheduled,
            createdAt: DateTime.now(),
          ),
        );
      }
    }
  }

  /// Membatalkan seluruh slot pengingat milik tugas ber-ID [taskId].
  Future<void> cancelTaskReminders(int taskId) async {
    await init();
    for (int slot = 0; slot < _maxTaskReminderSlots; slot++) {
      await _safeCancel(taskNotificationId(taskId, slot));
    }
    await _db.markNotificationLogsCancelled(NotificationRefType.task, taskId);
  }

  /// Menjadwalkan pengingat mingguan otomatis sebelum jadwal kuliah dimulai.
  Future<void> scheduleCourseReminder(CourseModel course) async {
    await init();
    if (course.id == null) {
      return;
    }

    await cancelCourseReminder(course.id!);

    if (!course.reminderEnabled || course.reminderMinutesBefore <= 0) {
      return;
    }
    if (!await _isSettingEnabled(
      DatabaseService.settingCourseRemindersEnabled,
    )) {
      return;
    }

    final DateTime nextReminderTime = _computeNextCourseTriggerTime(course);
    final int notificationId = courseNotificationId(course.id!);
    final String title = 'Kelas ${course.name} sebentar lagi';
    final String body =
        '${course.reminderMinutesBefore} menit menuju jam masuk '
        '(${course.startTimeFormatted}) di ${course.room} • ${course.lecturer}';

    final AndroidScheduleMode scheduleMode = await _resolveAndroidScheduleMode();
    final NotificationDetails details = NotificationDetails(
      android: AndroidNotificationDetails(
        _courseChannelId,
        'Jadwal Kuliah',
        channelDescription:
            'Pengingat otomatis sebelum jam perkuliahan dimulai.',
        importance: Importance.high,
        priority: Priority.high,
        category: AndroidNotificationCategory.event,
        color: Color(course.colorValue),
        styleInformation: BigTextStyleInformation(body),
      ),
      iOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
        presentBanner: true,
        presentList: true,
      ),
      macOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
        presentBanner: true,
        presentList: true,
      ),
      linux: const LinuxNotificationDetails(),
      windows: const WindowsNotificationDetails(),
    );

    final bool scheduled = await _scheduleZoned(
      id: notificationId,
      title: title,
      body: body,
      scheduledDateTime: nextReminderTime,
      details: details,
      androidScheduleMode: scheduleMode,
      payload: 'course:${course.id}',
      matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
    );

    if (scheduled) {
      await _db.insertNotificationLog(
        NotificationLogModel(
          notificationId: notificationId,
          refType: NotificationRefType.course,
          refId: course.id,
          title: title,
          body: body,
          scheduledAt: nextReminderTime,
          status: NotificationLogStatus.scheduled,
          createdAt: DateTime.now(),
        ),
      );
    }
  }

  /// Membatalkan pengingat mingguan milik mata kuliah ber-ID [courseId].
  Future<void> cancelCourseReminder(int courseId) async {
    await init();
    await _safeCancel(courseNotificationId(courseId));
    await _db.markNotificationLogsCancelled(
      NotificationRefType.course,
      courseId,
    );
  }

  /// Menjadwalkan ulang seluruh pengingat jadwal kuliah dan tugas aktif.
  Future<void> rescheduleAll({
    required List<CourseModel> courses,
    required List<TaskModel> tasks,
  }) async {
    await init();
    final Map<int, String> courseNamesById = <int, String>{
      for (final CourseModel c in courses)
        if (c.id != null) c.id!: c.name,
    };

    for (final CourseModel course in courses) {
      await scheduleCourseReminder(course);
    }

    for (final TaskModel task in tasks) {
      final String? courseName = task.courseId != null
          ? courseNamesById[task.courseId!]
          : null;
      await scheduleTaskReminders(task, courseName: courseName);
    }
  }

  /// Mengirim notifikasi uji langsung untuk memverifikasi konfigurasi di emulator/perangkat.
  Future<bool> showTestNotification() async {
    await init();
    final NotificationPermissionStatus permission = await requestPermissions();
    if (!permission.notificationsGranted) {
      return false;
    }

    const String title = 'TugasTrack • Uji Notifikasi Berhasil';
    final String body =
        'Notifikasi lokal dan exact reminder siap berjalan pada zona waktu '
        '$_currentTimezoneName.';

    const NotificationDetails details = NotificationDetails(
      android: AndroidNotificationDetails(
        _testChannelId,
        'Uji Notifikasi',
        channelDescription:
            'Saluran verifikasi fungsi notifikasi lokal di perangkat.',
        importance: Importance.high,
        priority: Priority.high,
        category: AndroidNotificationCategory.reminder,
        color: Color(0xFF2563EB),
        styleInformation: BigTextStyleInformation(
          'Notifikasi lokal TugasTrack berfungsi normal. Pengingat jadwal '
          'kuliah dan tenggat tugas prioritas Anda akan muncul tepat waktu.',
        ),
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
        presentBanner: true,
        presentList: true,
      ),
      macOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
        presentBanner: true,
        presentList: true,
      ),
      linux: LinuxNotificationDetails(),
      windows: WindowsNotificationDetails(),
    );

    await _plugin.show(
      id: testNotificationId,
      title: title,
      body: body,
      notificationDetails: details,
      payload: 'test',
    );

    await _db.insertNotificationLog(
      NotificationLogModel(
        notificationId: testNotificationId,
        refType: NotificationRefType.test,
        title: title,
        body: body,
        scheduledAt: DateTime.now(),
        status: NotificationLogStatus.sent,
        createdAt: DateTime.now(),
      ),
    );
    return true;
  }

  /// Mengambil daftar permintaan notifikasi yang saat ini aktif terjadwal di OS.
  Future<List<PendingNotificationRequest>> getPendingNotifications() async {
    await init();
    try {
      return await _plugin.pendingNotificationRequests();
    } on UnimplementedError {
      return <PendingNotificationRequest>[];
    }
  }

  /// Membatalkan seluruh notifikasi terjadwal maupun aktif.
  Future<void> cancelAllNotifications() async {
    await init();
    try {
      await _plugin.cancelAll();
    } on UnimplementedError catch (error) {
      debugPrint('cancelAll tidak didukung di platform ini: $error');
    }
    await _db.markAllScheduledLogsCancelled();
  }

  /// Menutup stream listener notifikasi.
  void dispose() {
    _tapController.close();
  }

  Future<bool> _scheduleZoned({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledDateTime,
    required NotificationDetails details,
    required AndroidScheduleMode androidScheduleMode,
    String? payload,
    DateTimeComponents? matchDateTimeComponents,
  }) async {
    if (!_supportsScheduledNotifications) {
      return false;
    }

    final tz.TZDateTime tzScheduledDate = tz.TZDateTime.from(
      scheduledDateTime,
      tz.local,
    );

    try {
      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: tzScheduledDate,
        notificationDetails: details,
        androidScheduleMode: androidScheduleMode,
        payload: payload,
        matchDateTimeComponents: matchDateTimeComponents,
      );
      return true;
    } on UnimplementedError catch (error) {
      debugPrint('zonedSchedule tidak didukung di platform ini: $error');
      return false;
    } catch (error) {
      debugPrint('Gagal menjadwalkan notifikasi ($id): $error');
      return false;
    }
  }

  Future<void> _safeCancel(int id) async {
    try {
      await _plugin.cancel(id: id);
    } on UnimplementedError {
      // Platform tanpa dukungan cancel tetap aman dilewati.
    }
  }

  DateTime _computeNextCourseTriggerTime(CourseModel course) {
    final DateTime now = DateTime.now();
    final int daysUntilCourse = (course.dayOfWeek - now.weekday + 7) % 7;
    final DateTime baseDay = DateTime(
      now.year,
      now.month,
      now.day,
    ).add(Duration(days: daysUntilCourse));

    final DateTime classStart = DateTime(
      baseDay.year,
      baseDay.month,
      baseDay.day,
      course.startHour,
      course.startMinute,
    );

    DateTime trigger = classStart.subtract(
      Duration(minutes: course.reminderMinutesBefore),
    );
    while (!trigger.isAfter(now.add(const Duration(seconds: 5)))) {
      trigger = trigger.add(const Duration(days: 7));
    }
    return trigger;
  }

  NotificationDetails _buildTaskNotificationDetails({
    required TaskModel task,
    required String body,
  }) {
    final bool isUrgent = task.priority == TaskPriority.tinggi;
    return NotificationDetails(
      android: AndroidNotificationDetails(
        isUrgent ? _urgentTaskChannelId : _standardTaskChannelId,
        isUrgent ? 'Tugas Prioritas Tinggi' : 'Pengingat Tenggat Tugas',
        channelDescription: isUrgent
            ? 'Pengingat bertingkat untuk tugas dengan prioritas Tinggi / Urgent.'
            : 'Pengingat tenggat tugas dengan prioritas Sedang dan Rendah.',
        importance: isUrgent ? Importance.max : Importance.high,
        priority: isUrgent ? Priority.max : Priority.high,
        category: AndroidNotificationCategory.reminder,
        color: _priorityAccentColor(task.priority),
        styleInformation: BigTextStyleInformation(body),
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
        presentBanner: true,
        presentList: true,
        interruptionLevel: isUrgent
            ? InterruptionLevel.timeSensitive
            : InterruptionLevel.active,
      ),
      macOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
        presentBanner: true,
        presentList: true,
      ),
      linux: const LinuxNotificationDetails(),
      windows: const WindowsNotificationDetails(),
    );
  }

  Color _priorityAccentColor(TaskPriority priority) {
    switch (priority) {
      case TaskPriority.tinggi:
        return const Color(0xFFDC2626);
      case TaskPriority.sedang:
        return const Color(0xFFD97706);
      case TaskPriority.rendah:
        return const Color(0xFF059669);
    }
  }

  String _buildTaskNotificationTitle(TaskModel task, String offsetLabel) {
    switch (task.priority) {
      case TaskPriority.tinggi:
        return 'Mendesak ($offsetLabel): ${task.title}';
      case TaskPriority.sedang:
        return 'Pengingat Tugas ($offsetLabel): ${task.title}';
      case TaskPriority.rendah:
        return 'Info Tenggat ($offsetLabel): ${task.title}';
    }
  }

  String _formatOffsetLabel(Duration offset) {
    if (offset.inDays >= 1) {
      return '${offset.inDays} hari';
    }
    if (offset.inHours >= 1) {
      return '${offset.inHours} jam';
    }
    return '${offset.inMinutes} menit';
  }
}
