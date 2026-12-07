import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'app_constants.dart';

/// Hasil perhitungan hitung mundur menuju tenggat waktu tugas.
class CountdownInfo {
  /// Membuat instance [CountdownInfo].
  const CountdownInfo({
    required this.label,
    required this.compactLabel,
    required this.isOverdue,
    required this.isCritical,
    required this.isSoon,
  });

  /// Teks hitung mundur lengkap, misalnya "3 jam 20 mnt lagi".
  final String label;

  /// Teks ringkas untuk badge kecil, misalnya "3j 20m".
  final String compactLabel;

  /// Menandakan tenggat sudah terlewat.
  final bool isOverdue;

  /// Menandakan sisa waktu kurang dari 3 jam atau sudah terlewat.
  final bool isCritical;

  /// Menandakan sisa waktu kurang dari 24 jam.
  final bool isSoon;
}

/// Helper pemformatan tanggal, waktu, dan hitung mundur berbahasa Indonesia (`id_ID`).
class DateHelper {
  DateHelper._();

  static const String _locale = 'id_ID';
  static bool _localeInitialized = false;

  /// Menginisialisasi data simbol tanggal lokalisasi Bahasa Indonesia.
  static Future<void> ensureInitialized() async {
    if (_localeInitialized) {
      return;
    }
    await initializeDateFormatting(_locale);
    Intl.defaultLocale = _locale;
    _localeInitialized = true;
  }

  /// Mengembalikan nama hari lengkap dalam Bahasa Indonesia.
  static String dayName(int weekday) =>
      AppConstants.dayNames[weekday] ?? 'Senin';

  /// Mengembalikan singkatan nama hari.
  static String shortDayName(int weekday) =>
      AppConstants.shortDayNames[weekday] ?? 'Sen';

  /// Format tanggal lengkap, misalnya `Senin, 7 Desember 2026`.
  static String formatFullDate(DateTime date) {
    return DateFormat('EEEE, d MMMM yyyy', _safeLocale()).format(date);
  }

  /// Format tanggal pendek, misalnya `7 Des 2026`.
  static String formatShortDate(DateTime date) {
    return DateFormat('d MMM yyyy', _safeLocale()).format(date);
  }

  /// Format hari, tanggal, dan jam, misalnya `Sen, 7 Des • 14:30`.
  static String formatDateTime(DateTime date) {
    return DateFormat('EEE, d MMM • HH:mm', _safeLocale()).format(date);
  }

  /// Format jam `HH:mm`.
  static String formatTime(DateTime date) {
    return DateFormat('HH:mm', _safeLocale()).format(date);
  }

  /// Format [TimeOfDay] menjadi `HH:mm`.
  static String formatTimeOfDay(TimeOfDay time) {
    final String h = time.hour.toString().padLeft(2, '0');
    final String m = time.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  /// Mengonversi [TimeOfDay] ke jumlah menit sejak pukul 00:00.
  static int timeOfDayToMinutes(TimeOfDay time) => time.hour * 60 + time.minute;

  /// Mengonversi menit sejak pukul 00:00 menjadi [TimeOfDay].
  static TimeOfDay minutesToTimeOfDay(int totalMinutes) {
    final int clamped = totalMinutes.clamp(0, 1439);
    return TimeOfDay(hour: clamped ~/ 60, minute: clamped % 60);
  }

  /// Mengecek apakah dua [DateTime] berada pada tanggal kalender yang sama.
  static bool isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// Mengembalikan awal minggu (Senin 00:00:00) yang mencakup [date].
  static DateTime startOfWeekMonday(DateTime date) {
    final DateTime dateOnly = DateTime(date.year, date.month, date.day);
    return dateOnly.subtract(Duration(days: date.weekday - DateTime.monday));
  }

  /// Mengembalikan akhir minggu (Minggu 23:59:59) yang mencakup [date].
  static DateTime endOfWeekSunday(DateTime date) {
    final DateTime monday = startOfWeekMonday(date);
    return monday.add(
      const Duration(days: 6, hours: 23, minutes: 59, seconds: 59),
    );
  }

  /// Menghitung label hitung mundur menuju [deadline] relatif terhadap [now].
  static CountdownInfo formatCountdown(DateTime deadline, {DateTime? now}) {
    final DateTime reference = now ?? DateTime.now();
    final Duration diff = deadline.difference(reference);

    if (diff.isNegative) {
      final Duration overdue = diff.abs();
      final String formatted = _formatDurationWords(overdue);
      final String compact = _formatDurationCompact(overdue);
      return CountdownInfo(
        label: 'Terlambat $formatted',
        compactLabel: '-$compact',
        isOverdue: true,
        isCritical: true,
        isSoon: true,
      );
    }

    if (diff.inSeconds < 60) {
      return const CountdownInfo(
        label: 'Kurang dari 1 menit lagi',
        compactLabel: '< 1 mnt',
        isOverdue: false,
        isCritical: true,
        isSoon: true,
      );
    }

    final String formatted = _formatDurationWords(diff);
    final String compact = _formatDurationCompact(diff);
    return CountdownInfo(
      label: '$formatted lagi',
      compactLabel: compact,
      isOverdue: false,
      isCritical: diff.inMinutes <= 180,
      isSoon: diff.inHours < 24,
    );
  }

  static String _formatDurationWords(Duration duration) {
    if (duration.inDays >= 1) {
      final int days = duration.inDays;
      final int hours = duration.inHours.remainder(24);
      if (hours == 0) {
        return '$days hari';
      }
      return '$days hari $hours jam';
    }
    if (duration.inHours >= 1) {
      final int hours = duration.inHours;
      final int minutes = duration.inMinutes.remainder(60);
      if (minutes == 0) {
        return '$hours jam';
      }
      return '$hours jam $minutes mnt';
    }
    return '${duration.inMinutes} menit';
  }

  static String _formatDurationCompact(Duration duration) {
    if (duration.inDays >= 1) {
      final int days = duration.inDays;
      final int hours = duration.inHours.remainder(24);
      return hours > 0 ? '${days}h ${hours}j' : '${days}h';
    }
    if (duration.inHours >= 1) {
      final int hours = duration.inHours;
      final int minutes = duration.inMinutes.remainder(60);
      return minutes > 0 ? '${hours}j ${minutes}m' : '${hours}j';
    }
    return '${duration.inMinutes}m';
  }

  static String? _safeLocale() => _localeInitialized ? _locale : null;
}
