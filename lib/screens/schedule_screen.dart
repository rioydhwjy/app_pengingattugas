import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/utils/app_constants.dart';
import '../core/utils/app_dialogs.dart';
import '../core/utils/date_helper.dart';
import '../models/course_model.dart';
import '../providers/course_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/task_provider.dart';
import '../widgets/empty_state_view.dart';
import '../widgets/schedule_tile.dart';
import 'course_form_screen.dart';

/// Halaman Manajemen Jadwal Kuliah dengan tab navigasi per hari (Senin-Sabtu).
class ScheduleScreen extends StatefulWidget {
  /// Membuat instance [ScheduleScreen].
  const ScheduleScreen({super.key});

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  CourseProvider? _courseProvider;

  @override
  void initState() {
    super.initState();
    final int initialDay = context.read<CourseProvider>().selectedDay;
    final int initialIndex = AppConstants.lectureDays
        .indexOf(initialDay)
        .clamp(0, AppConstants.lectureDays.length - 1);

    _tabController = TabController(
      length: AppConstants.lectureDays.length,
      vsync: this,
      initialIndex: initialIndex,
    );
    _tabController.addListener(_onTabChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final CourseProvider provider = context.read<CourseProvider>();
    if (_courseProvider != provider) {
      _courseProvider?.removeListener(_syncTabFromProvider);
      _courseProvider = provider;
      _courseProvider?.addListener(_syncTabFromProvider);
    }
  }

  void _onTabChanged() {
    if (_tabController.indexIsChanging) return;
    final int day = AppConstants.lectureDays[_tabController.index];
    context.read<CourseProvider>().selectDay(day);
  }

  void _syncTabFromProvider() {
    final CourseProvider? provider = _courseProvider;
    if (!mounted || provider == null) return;
    final int targetIndex = AppConstants.lectureDays.indexOf(
      provider.selectedDay,
    );
    if (targetIndex >= 0 && targetIndex != _tabController.index) {
      _tabController.animateTo(targetIndex);
    }
  }

  @override
  void dispose() {
    _courseProvider?.removeListener(_syncTabFromProvider);
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _openCourseForm({CourseModel? course, int? dayOfWeek}) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) =>
            CourseFormScreen(course: course, initialDay: dayOfWeek),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final CourseProvider courseProvider = context.watch<CourseProvider>();
    final TaskProvider taskProvider = context.watch<TaskProvider>();
    final SettingsProvider settingsProvider = context.read<SettingsProvider>();
    final DateTime now = DateTime.now();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Jadwal Kuliah'),
        actions: <Widget>[
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: Text(
                '${courseProvider.courses.length} matkul',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: false,
          tabs: AppConstants.lectureDays.map((int day) {
            final int count = courseProvider.coursesForDay(day).length;
            final bool isToday = now.weekday == day;
            return Tab(
              height: 48,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Text(
                    DateHelper.shortDayName(day),
                    style: TextStyle(
                      fontWeight: isToday ? FontWeight.w800 : null,
                    ),
                  ),
                  if (count > 0)
                    Text(
                      '$count',
                      style: TextStyle(
                        fontSize: 10.5,
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                ],
              ),
            );
          }).toList(),
        ),
      ),
      body: courseProvider.isLoading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: AppConstants.lectureDays.map((int day) {
                final List<CourseModel> dayCourses = courseProvider
                    .coursesForDay(day);
                if (dayCourses.isEmpty) {
                  return EmptyStateView(
                    icon: Icons.calendar_today_outlined,
                    title: 'Jadwal ${DateHelper.dayName(day)} Kosong',
                    subtitle:
                        'Belum ada mata kuliah terdaftar untuk hari ${DateHelper.dayName(day)}.',
                    actionLabel: 'Tambah Matkul ${DateHelper.dayName(day)}',
                    onAction: () => _openCourseForm(dayOfWeek: day),
                  );
                }

                return RefreshIndicator(
                  onRefresh: () => courseProvider.loadCourses(),
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
                    itemCount: dayCourses.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (BuildContext context, int index) {
                      final CourseModel course = dayCourses[index];
                      return ScheduleTile(
                        course: course,
                        isOngoing: course.isOngoingAt(now),
                        pendingTaskCount: course.id != null
                            ? taskProvider.pendingCountForCourse(course.id!)
                            : 0,
                        onTap: () => _openCourseForm(course: course),
                        onDelete: () =>
                            AppDialogs.deleteCourseWithConfirm(context, course),
                        onToggleReminder: (bool enabled) async {
                          await courseProvider.toggleCourseReminder(
                            course,
                            enabled,
                          );
                          await settingsProvider.refreshNotificationState();
                        },
                      );
                    },
                  ),
                );
              }).toList(),
            ),
    );
  }
}
