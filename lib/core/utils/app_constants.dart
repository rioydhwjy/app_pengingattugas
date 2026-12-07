import 'package:material_ui/material_ui.dart';

import '../../models/task_model.dart';

/// Konstanta domain akademik, jadwal hari kuliah, dan opsi pengingat TugasTrack.
class AppConstants {
  AppConstants._();

  static const String appName = 'TugasTrack';
  static const String appTagline =
      'Manajemen Jadwal Kuliah & Pengingat Tugas Prioritas';

  /// Daftar hari kuliah aktif Senin (1) hingga Sabtu (6).
  static const List<int> lectureDays = <int>[
    DateTime.monday,
    DateTime.tuesday,
    DateTime.wednesday,
    DateTime.thursday,
    DateTime.friday,
    DateTime.saturday,
  ];

  /// Nama lengkap hari dalam Bahasa Indonesia.
  static const Map<int, String> dayNames = <int, String>{
    DateTime.monday: 'Senin',
    DateTime.tuesday: 'Selasa',
    DateTime.wednesday: 'Rabu',
    DateTime.thursday: 'Kamis',
    DateTime.friday: 'Jumat',
    DateTime.saturday: 'Sabtu',
    DateTime.sunday: 'Minggu',
  };

  /// Singkatan nama hari untuk tab navigasi jadwal mingguan.
  static const Map<int, String> shortDayNames = <int, String>{
    DateTime.monday: 'Sen',
    DateTime.tuesday: 'Sel',
    DateTime.wednesday: 'Rab',
    DateTime.thursday: 'Kam',
    DateTime.friday: 'Jum',
    DateTime.saturday: 'Sab',
    DateTime.sunday: 'Min',
  };

  /// Pilihan jeda pengingat sebelum jam kuliah dimulai (dalam menit).
  static const List<int> courseReminderMinuteOptions = <int>[
    10,
    15,
    30,
    45,
    60,
  ];

  /// Mengembalikan label ramah pengguna untuk opsi jeda pengingat kelas.
  static String formatCourseReminderOption(int minutes) {
    if (minutes <= 0) {
      return 'Nonaktif';
    }
    if (minutes == 60) {
      return '1 jam sebelum kelas';
    }
    return '$minutes menit sebelum kelas';
  }

  /// Mengembalikan ikon yang mewakili tiap [TaskCategory].
  static IconData categoryIcon(TaskCategory category) {
    switch (category) {
      case TaskCategory.individu:
        return Icons.person_outline_rounded;
      case TaskCategory.kelompok:
        return Icons.groups_outlined;
      case TaskCategory.praktikum:
        return Icons.science_outlined;
      case TaskCategory.kuis:
        return Icons.quiz_outlined;
      case TaskCategory.proyekUjian:
        return Icons.workspace_premium_outlined;
    }
  }

  /// Mengembalikan ikon yang mewakili tiap [TaskPriority].
  static IconData priorityIcon(TaskPriority priority) {
    switch (priority) {
      case TaskPriority.tinggi:
        return Icons.priority_high_rounded;
      case TaskPriority.sedang:
        return Icons.bolt_rounded;
      case TaskPriority.rendah:
        return Icons.low_priority_rounded;
    }
  }
}
