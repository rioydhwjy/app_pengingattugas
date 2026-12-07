import '../../models/task_model.dart';

/// Mode penyortiran daftar tugas di aplikasi TugasTrack.
enum TaskSortMode {
  combinedUrgency(
    label: 'Prioritas & Tenggat',
    description: 'Kombinasi prioritas tertinggi dan tenggat terdekat',
  ),
  highestPriority(
    label: 'Prioritas Tertinggi',
    description: 'Urutkan Tinggi → Sedang → Rendah',
  ),
  nearestDeadline(
    label: 'Tenggat Terdekat',
    description: 'Urutkan berdasarkan waktu deadline paling dekat',
  );

  const TaskSortMode({
    required this.label,
    required this.description,
  });

  final String label;
  final String description;
}

/// Kalkulator skor urgensi dan komparator penyortiran otomatis tugas.
class PriorityCalculator {
  PriorityCalculator._();

  /// Penalti jam ekuivalen per tingkat prioritas untuk pengurutan kombinasi.
  ///
  /// Semakin kecil penaltinya, semakin tinggi posisi tugas pada daftar prioritas.
  static double _priorityPenaltyHours(TaskPriority priority) {
    switch (priority) {
      case TaskPriority.tinggi:
        return 0;
      case TaskPriority.sedang:
        return 24;
      case TaskPriority.rendah:
        return 72;
    }
  }

  /// Menghitung skor urgensi efektif dalam satuan jam ekuivalen.
  ///
  /// Nilai lebih kecil berarti tugas lebih mendesak untuk segera dikerjakan.
  static double effectiveUrgencyHours(TaskModel task, {DateTime? now}) {
    final DateTime reference = now ?? DateTime.now();
    final double hoursUntilDeadline =
        task.deadline.difference(reference).inMinutes / 60.0;
    return hoursUntilDeadline + _priorityPenaltyHours(task.priority);
  }

  /// Mengurutkan dua tugas berdasarkan [mode] penyortiran aktif.
  ///
  /// Tugas yang belum selesai selalu ditempatkan di atas tugas yang selesai.
  static int compareTasks(
    TaskModel a,
    TaskModel b, {
    TaskSortMode mode = TaskSortMode.combinedUrgency,
    DateTime? now,
  }) {
    if (a.isCompleted != b.isCompleted) {
      return a.isCompleted ? 1 : -1;
    }

    // Tugas yang sudah selesai diurutkan dari yang terbaru diselesaikan.
    if (a.isCompleted && b.isCompleted) {
      final DateTime aDone = a.completedAt ?? a.deadline;
      final DateTime bDone = b.completedAt ?? b.deadline;
      return bDone.compareTo(aDone);
    }

    switch (mode) {
      case TaskSortMode.combinedUrgency:
        final double scoreA = effectiveUrgencyHours(a, now: now);
        final double scoreB = effectiveUrgencyHours(b, now: now);
        final int scoreCompare = scoreA.compareTo(scoreB);
        if (scoreCompare != 0) {
          return scoreCompare;
        }
        final int prioCompare = a.priority.sortWeight.compareTo(
          b.priority.sortWeight,
        );
        if (prioCompare != 0) {
          return prioCompare;
        }
        return a.deadline.compareTo(b.deadline);

      case TaskSortMode.highestPriority:
        final int prioCompare = a.priority.sortWeight.compareTo(
          b.priority.sortWeight,
        );
        if (prioCompare != 0) {
          return prioCompare;
        }
        return a.deadline.compareTo(b.deadline);

      case TaskSortMode.nearestDeadline:
        final int deadlineCompare = a.deadline.compareTo(b.deadline);
        if (deadlineCompare != 0) {
          return deadlineCompare;
        }
        return a.priority.sortWeight.compareTo(b.priority.sortWeight);
    }
  }

  /// Memberikan saran prioritas otomatis berdasarkan kedekatan [deadline].
  static TaskPriority suggestPriorityForDeadline(
    DateTime deadline, {
    DateTime? now,
  }) {
    final Duration remaining = deadline.difference(now ?? DateTime.now());
    if (remaining.inHours <= 24) {
      return TaskPriority.tinggi;
    }
    if (remaining.inDays <= 3) {
      return TaskPriority.sedang;
    }
    return TaskPriority.rendah;
  }

  /// Ringkasan jadwal pengingat yang akan dibuat untuk [priority].
  static String reminderScheduleSummary(TaskPriority priority) {
    switch (priority) {
      case TaskPriority.tinggi:
        return 'Pengingat otomatis: H-1 hari, H-3 jam, dan H-30 menit sebelum deadline.';
      case TaskPriority.sedang:
        return 'Pengingat otomatis: H-1 hari dan H-2 jam sebelum deadline.';
      case TaskPriority.rendah:
        return 'Pengingat otomatis: H-3 jam sebelum deadline.';
    }
  }
}
