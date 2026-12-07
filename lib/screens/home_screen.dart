import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_colors.dart';
import '../core/utils/app_dialogs.dart';
import '../core/utils/date_helper.dart';
import '../models/course_model.dart';
import '../models/task_model.dart';
import '../providers/course_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/task_provider.dart';
import '../widgets/empty_state_view.dart';
import '../widgets/progress_summary_card.dart';
import '../widgets/schedule_tile.dart';
import '../widgets/task_priority_card.dart';
import 'course_form_screen.dart';
import 'task_form_screen.dart';

/// Halaman Dashboard Beranda yang menampilkan ringkasan jadwal kuliah hari ini,
/// progres penyelesaian tugas harian/mingguan, serta daftar tugas mendesak.
class HomeScreen extends StatefulWidget {
  /// Membuat instance [HomeScreen].
  const HomeScreen({super.key, required this.onNavigateToTab});

  /// Callback untuk berpindah ke tab navigasi utama tertentu.
  final ValueChanged<int> onNavigateToTab;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Timer? _clockTimer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _clockTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) {
        setState(() => _now = DateTime.now());
      }
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    super.dispose();
  }

  String _greetingText(DateTime now) {
    final int hour = now.hour;
    if (hour < 11) return 'Selamat Pagi';
    if (hour < 15) return 'Selamat Siang';
    if (hour < 18) return 'Selamat Sore';
    return 'Selamat Malam';
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;

    final CourseProvider courseProvider = context.watch<CourseProvider>();
    final TaskProvider taskProvider = context.watch<TaskProvider>();
    final SettingsProvider settingsProvider = context.watch<SettingsProvider>();

    final CourseDashboardStatus todayStatus = courseProvider.getTodayHighlight(
      _now,
    );
    final List<TaskModel> urgentTasks = taskProvider.urgentPendingTasks;
    final List<TaskModel> previewUrgentTasks = urgentTasks.take(5).toList();

    final bool needsPermissionBanner =
        !settingsProvider.permissionStatus.notificationsGranted;

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () async {
          setState(() => _now = DateTime.now());
          await Future.wait<void>(<Future<void>>[
            courseProvider.loadCourses(),
            taskProvider.loadTasks(),
            settingsProvider.refreshNotificationState(),
          ]);
        },
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: <Widget>[
            SliverAppBar(
              floating: true,
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    '${_greetingText(_now)}!',
                    style: theme.textTheme.titleLarge,
                  ),
                  Text(
                    DateHelper.formatFullDate(_now),
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
              actions: <Widget>[
                if (taskProvider.urgentPriorityPendingCount > 0)
                  Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: ActionChip(
                      avatar: Icon(
                        Icons.priority_high_rounded,
                        size: 16,
                        color: AppColors.danger,
                      ),
                      label: Text(
                        '${taskProvider.urgentPriorityPendingCount} Mendesak',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      onPressed: () => widget.onNavigateToTab(2),
                    ),
                  ),
              ],
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              sliver: SliverList(
                delegate: SliverChildListDelegate(<Widget>[
                  if (needsPermissionBanner) ...<Widget>[
                    _PermissionWarningCard(
                      onActivate: () async {
                        await settingsProvider.requestPermissions();
                      },
                    ),
                    const SizedBox(height: 16),
                  ],

                  // 1. Sorotan Jadwal Kuliah Hari Ini
                  _SectionHeader(
                    title: 'Jadwal Kuliah Hari Ini',
                    actionLabel: 'Lihat Semua',
                    onAction: () {
                      if (_now.weekday <= DateTime.saturday) {
                        courseProvider.selectDay(_now.weekday);
                      }
                      widget.onNavigateToTab(1);
                    },
                  ),
                  const SizedBox(height: 10),
                  _TodayScheduleHighlight(
                    now: _now,
                    status: todayStatus,
                    taskProvider: taskProvider,
                    onAddCourse: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<bool>(
                          builder: (_) => CourseFormScreen(
                            initialDay: _now.weekday <= DateTime.saturday
                                ? _now.weekday
                                : DateTime.monday,
                          ),
                        ),
                      );
                    },
                    onOpenCourse: (CourseModel course) {
                      Navigator.of(context).push(
                        MaterialPageRoute<bool>(
                          builder: (_) => CourseFormScreen(course: course),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 20),

                  // 2. Indikator Progres Penyelesaian Tugas Harian/Mingguan
                  ProgressSummaryCard(
                    dailyProgress: taskProvider.getDailyProgress(_now),
                    weeklyProgress: taskProvider.getWeeklyProgress(_now),
                    pendingCount: taskProvider.pendingCount,
                    overdueCount: taskProvider.overdueCount,
                  ),
                  const SizedBox(height: 20),

                  // 3. Daftar Tugas Mendesak dengan Countdown
                  _SectionHeader(
                    title: 'Tugas Mendesak',
                    subtitle: urgentTasks.isEmpty
                        ? null
                        : 'Diurutkan otomatis dari prioritas & tenggat terdekat',
                    actionLabel: urgentTasks.length > 5
                        ? 'Semua (${urgentTasks.length})'
                        : 'Daftar Tugas',
                    onAction: () => widget.onNavigateToTab(2),
                  ),
                  const SizedBox(height: 10),
                  if (taskProvider.isLoading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 32),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (previewUrgentTasks.isEmpty)
                    Card(
                      child: EmptyStateView(
                        icon: Icons.celebration_outlined,
                        title: 'Semua Tugas Beres!',
                        subtitle:
                            'Belum ada tugas aktif yang mendesak saat ini. '
                            'Tambahkan tugas baru agar pengingat terjadwal otomatis.',
                        actionLabel: 'Tambah Tugas Baru',
                        onAction: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<bool>(
                              builder: (_) => const TaskFormScreen(),
                            ),
                          );
                        },
                      ),
                    )
                  else
                    ...previewUrgentTasks.map((TaskModel task) {
                      final CourseModel? course = courseProvider.getCourseById(
                        task.courseId,
                      );
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: TaskPriorityCard(
                          task: task,
                          course: course,
                          onToggleComplete: () =>
                              AppDialogs.toggleTaskCompletion(context, task),
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<bool>(
                                builder: (_) => TaskFormScreen(task: task),
                              ),
                            );
                          },
                          onEdit: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<bool>(
                                builder: (_) => TaskFormScreen(task: task),
                              ),
                            );
                          },
                          onDelete: () =>
                              AppDialogs.deleteTaskWithConfirm(context, task),
                        ),
                      );
                    }),

                  if (urgentTasks.length > 5) ...<Widget>[
                    const SizedBox(height: 4),
                    OutlinedButton.icon(
                      onPressed: () => widget.onNavigateToTab(2),
                      icon: Icon(
                        Icons.arrow_forward_rounded,
                        color: colorScheme.primary,
                      ),
                      label: Text(
                        'Lihat ${urgentTasks.length - 5} tugas aktif lainnya',
                      ),
                    ),
                  ],
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PermissionWarningCard extends StatelessWidget {
  const _PermissionWarningCard({required this.onActivate});

  final VoidCallback onActivate;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: <Widget>[
          const Icon(
            Icons.notifications_paused_rounded,
            color: AppColors.warning,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Izin Notifikasi Belum Aktif',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurface,
                  ),
                ),
                Text(
                  'Aktifkan izin agar pengingat kelas & deadline bisa muncul tepat waktu.',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: onActivate,
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 38),
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
            child: const Text('Aktifkan'),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(title, style: theme.textTheme.titleMedium),
              if (subtitle != null)
                Text(subtitle!, style: theme.textTheme.bodySmall),
            ],
          ),
        ),
        if (actionLabel != null && onAction != null)
          TextButton(onPressed: onAction, child: Text(actionLabel!)),
      ],
    );
  }
}

class _TodayScheduleHighlight extends StatelessWidget {
  const _TodayScheduleHighlight({
    required this.now,
    required this.status,
    required this.taskProvider,
    required this.onAddCourse,
    required this.onOpenCourse,
  });

  final DateTime now;
  final CourseDashboardStatus status;
  final TaskProvider taskProvider;
  final VoidCallback onAddCourse;
  final ValueChanged<CourseModel> onOpenCourse;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;

    if (now.weekday == DateTime.sunday) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: colorScheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.weekend_outlined,
                  color: colorScheme.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Hari Minggu • Tidak Ada Perkuliahan',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Gunakan waktu luang untuk mencicil tugas prioritas minggu depan.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (status.todayCourses.isEmpty) {
      return Card(
        child: EmptyStateView(
          icon: Icons.event_available_outlined,
          title: 'Belum Ada Jadwal Hari ${DateHelper.dayName(now.weekday)}',
          subtitle:
              'Tambahkan jadwal mata kuliah agar kelas yang berlangsung & berikutnya tampil otomatis di sini.',
          actionLabel: 'Tambah Jadwal',
          onAction: onAddCourse,
        ),
      );
    }

    final CourseModel? ongoing = status.ongoingCourse;
    final CourseModel? next = status.nextCourse;

    if (ongoing == null && next == null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.success.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.check_circle_outline_rounded,
                  color: AppColors.success,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Seluruh Kelas Hari Ini Selesai',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${status.finishedTodayCount} mata kuliah hari ${DateHelper.dayName(now.weekday)} telah berakhir.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: <Widget>[
        if (ongoing != null)
          ScheduleTile(
            course: ongoing,
            isOngoing: true,
            pendingTaskCount: ongoing.id != null
                ? taskProvider.pendingCountForCourse(ongoing.id!)
                : 0,
            onTap: () => onOpenCourse(ongoing),
          ),
        if (ongoing != null && next != null) const SizedBox(height: 10),
        if (next != null) ...<Widget>[
          ScheduleTile(
            course: next,
            isNext: true,
            pendingTaskCount: next.id != null
                ? taskProvider.pendingCountForCourse(next.id!)
                : 0,
            onTap: () => onOpenCourse(next),
          ),
        ],
      ],
    );
  }
}
