import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'package:app_pengingattugas/core/utils/date_helper.dart';
import 'package:app_pengingattugas/core/utils/priority_calculator.dart';
import 'package:app_pengingattugas/main.dart';
import 'package:app_pengingattugas/models/course_model.dart';
import 'package:app_pengingattugas/models/notification_log_model.dart';
import 'package:app_pengingattugas/models/task_model.dart';
import 'package:app_pengingattugas/providers/course_provider.dart';
import 'package:app_pengingattugas/providers/settings_provider.dart';
import 'package:app_pengingattugas/providers/task_provider.dart';

void main() {
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await DateHelper.ensureInitialized();
  });

  group('Model & Domain Logic Tests', () {
    test('CourseModel toMap dan fromMap roundtrip akurat', () {
      final CourseModel course = CourseModel(
        id: 12,
        name: 'Pemrograman Mobile',
        classCode: 'IF-302 / A',
        lecturer: 'Dr. Budi Santoso',
        room: 'Lab R.304',
        dayOfWeek: DateTime.monday,
        startMinutes: 8 * 60 + 30,
        endMinutes: 10 * 60 + 10,
        colorValue: 0xFF2563EB,
        reminderEnabled: true,
        reminderMinutesBefore: 15,
        createdAt: DateTime(2026, 12, 7, 8, 0),
      );

      final CourseModel decoded = CourseModel.fromMap(course.toMap());
      expect(decoded, course);
      expect(decoded.timeRangeFormatted, '08:30 - 10:10');
      expect(
        decoded.isOngoingAt(DateTime(2026, 12, 7, 9, 0)),
        isTrue,
      );
      expect(
        decoded.isUpcomingTodayAt(DateTime(2026, 12, 7, 8, 0)),
        isTrue,
      );
    });

    test('TaskModel toMap, fromMap, dan tier pengingat prioritas valid', () {
      final TaskModel task = TaskModel(
        id: 5,
        courseId: 12,
        title: 'Proyek UTS Flutter',
        description: 'Implementasi SQLite dan Local Notification',
        category: TaskCategory.proyekUjian,
        deadline: DateTime(2026, 12, 10, 23, 59),
        priority: TaskPriority.tinggi,
        isCompleted: false,
        createdAt: DateTime(2026, 12, 7, 10, 0),
      );

      final TaskModel decoded = TaskModel.fromMap(task.toMap());
      expect(decoded, task);
      expect(
        TaskPriority.tinggi.reminderOffsets,
        const <Duration>[
          Duration(days: 1),
          Duration(hours: 3),
          Duration(minutes: 30),
        ],
      );
      expect(
        TaskPriority.sedang.reminderOffsets,
        const <Duration>[Duration(days: 1), Duration(hours: 2)],
      );
    });

    test('NotificationLogModel toMap dan fromMap roundtrip akurat', () {
      final NotificationLogModel log = NotificationLogModel(
        id: 1,
        notificationId: 100000050,
        refType: NotificationRefType.task,
        refId: 5,
        title: 'Mendesak (1 hari): Proyek UTS',
        body: 'Tenggat 1 hari lagi',
        scheduledAt: DateTime(2026, 12, 9, 23, 59),
        status: NotificationLogStatus.scheduled,
        createdAt: DateTime(2026, 12, 7, 10, 0),
      );

      expect(NotificationLogModel.fromMap(log.toMap()), log);
    });

    test('PriorityCalculator mengurutkan prioritas & tenggat terdekat', () {
      final DateTime now = DateTime(2026, 12, 7, 12, 0);
      final TaskModel lowNear = TaskModel(
        id: 1,
        title: 'Catatan Bacaan',
        category: TaskCategory.individu,
        deadline: now.add(const Duration(hours: 12)),
        priority: TaskPriority.rendah,
        createdAt: now,
      );
      final TaskModel highTomorrow = TaskModel(
        id: 2,
        title: 'Laporan Praktikum',
        category: TaskCategory.praktikum,
        deadline: now.add(const Duration(hours: 24)),
        priority: TaskPriority.tinggi,
        createdAt: now,
      );
      final TaskModel mediumLater = TaskModel(
        id: 3,
        title: 'Kuis Mingguan',
        category: TaskCategory.kuis,
        deadline: now.add(const Duration(hours: 30)),
        priority: TaskPriority.sedang,
        createdAt: now,
      );
      final TaskModel completedUrgent = TaskModel(
        id: 4,
        title: 'Tugas Sudah Selesai',
        category: TaskCategory.individu,
        deadline: now.add(const Duration(hours: 1)),
        priority: TaskPriority.tinggi,
        isCompleted: true,
        completedAt: now,
        createdAt: now,
      );

      final List<TaskModel> list = <TaskModel>[
        completedUrgent,
        lowNear,
        mediumLater,
        highTomorrow,
      ]..sort(
          (TaskModel a, TaskModel b) => PriorityCalculator.compareTasks(
            a,
            b,
            mode: TaskSortMode.combinedUrgency,
            now: now,
          ),
        );

      expect(list.map((TaskModel t) => t.id).toList(), <int>[2, 3, 1, 4]);
    });
  });

  group('TugasTrackApp Widget Tests', () {
    testWidgets('Navigasi utama 4 tab & tombol Uji Notifikasi tersedia', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        TugasTrackApp(
          autoLoadData: false,
          courseProvider: CourseProvider(),
          taskProvider: TaskProvider(),
          settingsProvider: SettingsProvider(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Beranda'), findsOneWidget);
      expect(find.text('Jadwal'), findsOneWidget);
      expect(find.text('Tugas'), findsOneWidget);
      expect(find.text('Pengaturan'), findsOneWidget);

      await tester.tap(find.text('Jadwal'));
      await tester.pumpAndSettle();
      expect(find.text('Jadwal Kuliah'), findsOneWidget);

      await tester.tap(find.text('Tugas'));
      await tester.pumpAndSettle();
      expect(find.text('Daftar Tugas'), findsOneWidget);

      await tester.tap(find.text('Pengaturan'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(FilledButton, 'Uji Notifikasi'), findsOneWidget);
    });
  });
}
