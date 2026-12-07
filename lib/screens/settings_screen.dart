import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_colors.dart';
import '../core/utils/app_constants.dart';
import '../core/utils/app_dialogs.dart';
import '../core/utils/date_helper.dart';
import '../models/notification_log_model.dart';
import '../providers/course_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/task_provider.dart';
import '../services/notification_service.dart';

/// Halaman Pengaturan: status izin notifikasi Android 13+, tombol Uji Notifikasi,
/// preferensi pengingat global, tema aplikasi, dan riwayat notifikasi SQLite.
class SettingsScreen extends StatelessWidget {
  /// Membuat instance [SettingsScreen].
  const SettingsScreen({super.key});

  Future<void> _handleTestNotification(BuildContext context) async {
    final SettingsProvider settings = context.read<SettingsProvider>();
    final bool sent = await settings.sendTestNotification();

    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          sent
              ? 'Notifikasi uji berhasil dikirim! Periksa bilah notifikasi perangkat.'
              : 'Izin notifikasi belum diberikan. Silakan aktifkan di Pengaturan Sistem.',
        ),
      ),
    );
  }

  Future<void> _handleResetData(BuildContext context) async {
    final bool confirmed = await AppDialogs.confirm(
      context,
      title: 'Reset Seluruh Data?',
      message:
          'Semua jadwal kuliah, daftar tugas, dan riwayat notifikasi lokal akan dihapus permanen.',
      confirmLabel: 'Reset Data',
    );
    if (!confirmed || !context.mounted) return;

    final SettingsProvider settings = context.read<SettingsProvider>();
    final CourseProvider courses = context.read<CourseProvider>();
    final TaskProvider tasks = context.read<TaskProvider>();

    await settings.clearAllAppData(
      onReload: () async {
        await courses.loadCourses();
        await tasks.loadTasks();
      },
    );

    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Seluruh data aplikasi berhasil direset.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;

    final SettingsProvider settings = context.watch<SettingsProvider>();
    final CourseProvider courses = context.watch<CourseProvider>();
    final TaskProvider tasks = context.watch<TaskProvider>();
    final NotificationPermissionStatus perms = settings.permissionStatus;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pengaturan'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Segarkan status izin & log',
            onPressed: () => settings.refreshNotificationState(),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => settings.refreshNotificationState(),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
          children: <Widget>[
            // 1. Kartu Uji & Status Notifikasi
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: colorScheme.primary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.notifications_active_rounded,
                            color: colorScheme.primary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'Pusat Notifikasi Lokal',
                                style: theme.textTheme.titleMedium,
                              ),
                              Text(
                                'Zona waktu: ${settings.currentTimezoneName} • '
                                '${settings.pendingNotificationCount} jadwal aktif',
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _PermissionStatusRow(
                      label: 'Izin Notifikasi (Android 13+)',
                      granted: perms.notificationsGranted,
                    ),
                    const SizedBox(height: 8),
                    _PermissionStatusRow(
                      label: 'Izin Alarm Presisi (Exact Alarm)',
                      granted: perms.exactAlarmGranted,
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              await settings.requestPermissions();
                            },
                            icon: const Icon(Icons.verified_user_outlined, size: 18),
                            label: const Text('Minta Izin'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () =>
                                settings.openSystemNotificationSettings(),
                            icon: const Icon(Icons.settings_outlined, size: 18),
                            label: const Text('Pengaturan OS'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: settings.isSendingTestNotification
                            ? null
                            : () => _handleTestNotification(context),
                        icon: settings.isSendingTestNotification
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.send_rounded),
                        label: const Text('Uji Notifikasi'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),

            // 2. Preferensi Pengingat
            Text('Preferensi Pengingat', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Card(
              child: Column(
                children: <Widget>[
                  SwitchListTile.adaptive(
                    title: const Text(
                      'Pengingat Tenggat Tugas',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: const Text(
                      'Notifikasi bertingkat sesuai prioritas Tinggi, Sedang, dan Rendah.',
                    ),
                    value: settings.taskRemindersEnabled,
                    onChanged: (bool value) => settings.setTaskRemindersEnabled(
                      value,
                      courses: courses.courses,
                      tasks: tasks.allTasks,
                    ),
                  ),
                  const Divider(height: 1),
                  SwitchListTile.adaptive(
                    title: const Text(
                      'Pengingat Jadwal Kuliah',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: const Text(
                      'Pengingat mingguan otomatis sebelum jam masuk perkuliahan.',
                    ),
                    value: settings.courseRemindersEnabled,
                    onChanged: (bool value) =>
                        settings.setCourseRemindersEnabled(
                          value,
                          courses: courses.courses,
                          tasks: tasks.allTasks,
                        ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    title: const Text(
                      'Default Pengingat Sebelum Kelas',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      AppConstants.formatCourseReminderOption(
                        settings.defaultCourseReminderMinutes,
                      ),
                    ),
                    trailing: DropdownButton<int>(
                      value: AppConstants.courseReminderMinuteOptions.contains(
                        settings.defaultCourseReminderMinutes,
                      )
                          ? settings.defaultCourseReminderMinutes
                          : 15,
                      underline: const SizedBox.shrink(),
                      items: AppConstants.courseReminderMinuteOptions.map((
                        int minutes,
                      ) {
                        return DropdownMenuItem<int>(
                          value: minutes,
                          child: Text('$minutes menit'),
                        );
                      }).toList(),
                      onChanged: (int? value) {
                        if (value != null) {
                          settings.setDefaultCourseReminderMinutes(value);
                        }
                      },
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // 3. Tampilan Aplikasi
            Text('Tampilan Aplikasi', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Mode Tema',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<ThemeMode>(
                        segments: const <ButtonSegment<ThemeMode>>[
                          ButtonSegment<ThemeMode>(
                            value: ThemeMode.system,
                            icon: Icon(Icons.brightness_auto_outlined),
                            label: Text('Sistem'),
                          ),
                          ButtonSegment<ThemeMode>(
                            value: ThemeMode.light,
                            icon: Icon(Icons.light_mode_outlined),
                            label: Text('Terang'),
                          ),
                          ButtonSegment<ThemeMode>(
                            value: ThemeMode.dark,
                            icon: Icon(Icons.dark_mode_outlined),
                            label: Text('Gelap'),
                          ),
                        ],
                        selected: <ThemeMode>{settings.themeMode},
                        onSelectionChanged: (Set<ThemeMode> selection) {
                          settings.setThemeMode(selection.first);
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),

            // 4. Riwayat Notifikasi (Offline SQLite)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Text('Riwayat Notifikasi', style: theme.textTheme.titleMedium),
                if (settings.notificationLogs.isNotEmpty)
                  TextButton(
                    onPressed: () => settings.clearNotificationLogs(),
                    child: const Text('Bersihkan'),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Card(
              child: settings.notificationLogs.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: <Widget>[
                          Icon(
                            Icons.history_rounded,
                            size: 30,
                            color: colorScheme.outline,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Belum ada riwayat notifikasi tercatat.',
                            style: theme.textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    )
                  : Column(
                      children: settings.notificationLogs
                          .take(15)
                          .map((NotificationLogModel log) {
                            return _NotificationLogTile(log: log);
                          })
                          .toList(),
                    ),
            ),
            const SizedBox(height: 22),

            // 5. Manajemen Data Offline
            OutlinedButton.icon(
              onPressed: () => _handleResetData(context),
              style: OutlinedButton.styleFrom(
                foregroundColor: colorScheme.error,
                side: BorderSide(color: colorScheme.error.withValues(alpha: 0.5)),
              ),
              icon: const Icon(Icons.delete_forever_outlined),
              label: const Text('Reset Seluruh Data Lokal'),
            ),
          ],
        ),
      ),
    );
  }
}

class _PermissionStatusRow extends StatelessWidget {
  const _PermissionStatusRow({required this.label, required this.granted});

  final String label;
  final bool granted;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color statusColor = granted ? AppColors.success : AppColors.warning;
    return Row(
      children: <Widget>[
        Icon(
          granted ? Icons.check_circle_rounded : Icons.error_outline_rounded,
          size: 18,
          color: statusColor,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurface,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: statusColor.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            granted ? 'Aktif' : 'Belum Aktif',
            style: TextStyle(
              color: statusColor,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _NotificationLogTile extends StatelessWidget {
  const _NotificationLogTile({required this.log});

  final NotificationLogModel log;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color statusColor = switch (log.status) {
      NotificationLogStatus.sent => AppColors.success,
      NotificationLogStatus.scheduled => AppColors.info,
      NotificationLogStatus.cancelled => theme.colorScheme.outline,
    };

    final IconData typeIcon = switch (log.refType) {
      NotificationRefType.task => Icons.assignment_outlined,
      NotificationRefType.course => Icons.school_outlined,
      NotificationRefType.test => Icons.notifications_active_outlined,
    };

    return ListTile(
      dense: true,
      leading: CircleAvatar(
        radius: 18,
        backgroundColor: statusColor.withValues(alpha: 0.14),
        child: Icon(typeIcon, size: 18, color: statusColor),
      ),
      title: Text(
        log.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodyMedium?.copyWith(
          fontWeight: FontWeight.w600,
          color: theme.colorScheme.onSurface,
        ),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            log.body,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 2),
          Text(
            '${DateHelper.formatDateTime(log.scheduledAt)} • ${log.status.label}',
            style: theme.textTheme.bodySmall?.copyWith(
              fontSize: 11,
              color: statusColor,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
