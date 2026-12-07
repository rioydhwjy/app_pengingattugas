import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/course_model.dart';
import '../../models/task_model.dart';
import '../../providers/course_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/task_provider.dart';

/// Kumpulan helper dialog konfirmasi dan aksi mutasi UI agar konsisten
/// di seluruh halaman TugasTrack tanpa duplikasi kode.
class AppDialogs {
  AppDialogs._();

  /// Menampilkan dialog konfirmasi standar Material 3 dan mengembalikan `true`
  /// apabila pengguna menyetujui tindakan.
  static Future<bool> confirm(
    BuildContext context, {
    required String title,
    required String message,
    String confirmLabel = 'Hapus',
    bool isDestructive = true,
  }) async {
    final bool? result = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        final ColorScheme colorScheme = Theme.of(dialogContext).colorScheme;
        return AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              style: isDestructive
                  ? FilledButton.styleFrom(
                      backgroundColor: colorScheme.error,
                      foregroundColor: colorScheme.onError,
                    )
                  : null,
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(confirmLabel),
            ),
          ],
        );
      },
    );
    return result ?? false;
  }

  /// Mengubah status selesai tugas, menyinkronkan notifikasi, dan menampilkan SnackBar.
  static Future<void> toggleTaskCompletion(
    BuildContext context,
    TaskModel task,
  ) async {
    final CourseProvider courseProvider = context.read<CourseProvider>();
    final TaskProvider taskProvider = context.read<TaskProvider>();
    final SettingsProvider settingsProvider = context.read<SettingsProvider>();
    final CourseModel? course = courseProvider.getCourseById(task.courseId);

    final bool willComplete = !task.isCompleted;
    await taskProvider.toggleTaskCompletion(task, courseName: course?.name);
    await settingsProvider.refreshNotificationState();

    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          willComplete
              ? 'Tugas "${task.title}" selesai. Pengingat otomatis dibatalkan.'
              : 'Tugas "${task.title}" dibuka kembali & pengingat dijadwalkan ulang.',
        ),
      ),
    );
  }

  /// Menghapus tugas setelah konfirmasi dan menyinkronkan notifikasi.
  static Future<void> deleteTaskWithConfirm(
    BuildContext context,
    TaskModel task,
  ) async {
    if (task.id == null) return;
    final bool approved = await confirm(
      context,
      title: 'Hapus Tugas?',
      message:
          'Tugas "${task.title}" beserta seluruh pengingat terjadwalnya akan dihapus permanen.',
    );
    if (!approved || !context.mounted) return;

    final TaskProvider taskProvider = context.read<TaskProvider>();
    final SettingsProvider settingsProvider = context.read<SettingsProvider>();
    await taskProvider.deleteTask(task.id!);
    await settingsProvider.refreshNotificationState();

    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Tugas "${task.title}" dihapus.')),
    );
  }

  /// Menghapus jadwal mata kuliah setelah konfirmasi serta memperbarui tautan tugas.
  static Future<void> deleteCourseWithConfirm(
    BuildContext context,
    CourseModel course,
  ) async {
    if (course.id == null) return;
    final bool approved = await confirm(
      context,
      title: 'Hapus Mata Kuliah?',
      message:
          'Jadwal "${course.name}" dan pengingat kelasnya akan dihapus. '
          'Tugas yang terhubung tetap disimpan sebagai tugas umum.',
    );
    if (!approved || !context.mounted) return;

    final CourseProvider courseProvider = context.read<CourseProvider>();
    final TaskProvider taskProvider = context.read<TaskProvider>();
    final SettingsProvider settingsProvider = context.read<SettingsProvider>();

    await courseProvider.deleteCourse(course.id!);
    await taskProvider.handleCourseDeleted(course.id!);
    await settingsProvider.refreshNotificationState();

    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Jadwal "${course.name}" dihapus.')),
    );
  }
}
