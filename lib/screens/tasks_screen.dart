import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_colors.dart';
import '../core/utils/app_dialogs.dart';
import '../core/utils/priority_calculator.dart';
import '../models/course_model.dart';
import '../models/task_model.dart';
import '../providers/course_provider.dart';
import '../providers/task_provider.dart';
import '../widgets/empty_state_view.dart';
import '../widgets/task_priority_card.dart';
import 'task_form_screen.dart';

/// Halaman Manajemen Daftar Tugas, Filter Status, Penyortiran Prioritas, dan CRUD.
class TasksScreen extends StatefulWidget {
  /// Membuat instance [TasksScreen].
  const TasksScreen({super.key});

  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openTaskForm({TaskModel? task}) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => TaskFormScreen(task: task),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final TaskProvider taskProvider = context.watch<TaskProvider>();
    final CourseProvider courseProvider = context.watch<CourseProvider>();
    final List<TaskModel> tasks = taskProvider.filteredTasks;

    final bool hasAdditionalFilter =
        taskProvider.priorityFilter != null ||
        taskProvider.courseFilterId != null ||
        taskProvider.searchQuery.isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Daftar Tugas'),
        actions: <Widget>[
          PopupMenuButton<TaskSortMode>(
            tooltip: 'Urutkan tugas',
            icon: const Icon(Icons.sort_rounded),
            initialValue: taskProvider.sortMode,
            onSelected: taskProvider.setSortMode,
            itemBuilder: (BuildContext context) {
              return TaskSortMode.values.map((TaskSortMode mode) {
                final bool selected = mode == taskProvider.sortMode;
                return PopupMenuItem<TaskSortMode>(
                  value: mode,
                  child: Row(
                    children: <Widget>[
                      Icon(
                        selected
                            ? Icons.check_circle_rounded
                            : Icons.radio_button_unchecked_rounded,
                        size: 18,
                        color: selected ? colorScheme.primary : null,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              mode.label,
                              style: TextStyle(
                                fontWeight: selected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                            Text(
                              mode.description,
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }).toList();
            },
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: TextField(
              controller: _searchController,
              onChanged: taskProvider.setSearchQuery,
              decoration: InputDecoration(
                hintText: 'Cari tugas, kategori, atau catatan...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: taskProvider.searchQuery.isNotEmpty
                    ? IconButton(
                        tooltip: 'Bersihkan pencarian',
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () {
                          _searchController.clear();
                          taskProvider.setSearchQuery('');
                        },
                      )
                    : null,
              ),
            ),
          ),

          // Filter Status (Belum Selesai / Selesai / Semua)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: TaskFilterStatus.values.map((TaskFilterStatus status) {
                final bool selected = taskProvider.statusFilter == status;
                final int count = switch (status) {
                  TaskFilterStatus.pending => taskProvider.pendingCount,
                  TaskFilterStatus.completed => taskProvider.completedCount,
                  TaskFilterStatus.all => taskProvider.allTasks.length,
                };
                return Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      right: status != TaskFilterStatus.all ? 8 : 0,
                    ),
                    child: ChoiceChip(
                      showCheckmark: false,
                      selected: selected,
                      onSelected: (_) => taskProvider.setStatusFilter(status),
                      label: SizedBox(
                        width: double.infinity,
                        child: Text(
                          '${status.label} ($count)',
                          textAlign: TextAlign.center,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 8),

          // Filter Prioritas + Mata Kuliah
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: <Widget>[
                FilterChip(
                  label: const Text('Semua Prioritas'),
                  selected: taskProvider.priorityFilter == null,
                  onSelected: (_) => taskProvider.setPriorityFilter(null),
                ),
                const SizedBox(width: 8),
                ...TaskPriority.values.map((TaskPriority priority) {
                  final PriorityColorPalette palette =
                      AppColors.priorityPalette(priority, theme.brightness);
                  final bool selected = taskProvider.priorityFilter == priority;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      selected: selected,
                      selectedColor: palette.background,
                      checkmarkColor: palette.foreground,
                      side: BorderSide(
                        color: selected
                            ? palette.foreground
                            : colorScheme.outlineVariant,
                      ),
                      label: Text(
                        priority.shortLabel,
                        style: TextStyle(
                          color: selected ? palette.foreground : null,
                          fontWeight: selected ? FontWeight.w700 : null,
                        ),
                      ),
                      onSelected: (_) => taskProvider.setPriorityFilter(
                        selected ? null : priority,
                      ),
                    ),
                  );
                }),
                if (courseProvider.courses.isNotEmpty)
                  _CourseFilterChip(
                    courses: courseProvider.courses,
                    selectedCourseId: taskProvider.courseFilterId,
                    onSelected: taskProvider.setCourseFilter,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),

          Expanded(
            child: taskProvider.isLoading
                ? const Center(child: CircularProgressIndicator())
                : tasks.isEmpty
                ? EmptyStateView(
                    icon: hasAdditionalFilter
                        ? Icons.filter_alt_off_outlined
                        : Icons.assignment_turned_in_outlined,
                    title: hasAdditionalFilter
                        ? 'Tidak Ada Tugas yang Cocok'
                        : taskProvider.statusFilter ==
                              TaskFilterStatus.completed
                        ? 'Belum Ada Tugas Selesai'
                        : 'Belum Ada Tugas Aktif',
                    subtitle: hasAdditionalFilter
                        ? 'Coba ubah atau reset filter pencarian untuk melihat tugas lainnya.'
                        : 'Tambahkan tugas kuliah pertama Anda agar pengingat prioritas aktif.',
                    actionLabel: hasAdditionalFilter
                        ? 'Reset Filter'
                        : 'Tambah Tugas',
                    onAction: () {
                      if (hasAdditionalFilter) {
                        _searchController.clear();
                        taskProvider.clearFilters();
                      } else {
                        _openTaskForm();
                      }
                    },
                  )
                : RefreshIndicator(
                    onRefresh: () => taskProvider.loadTasks(),
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 96),
                      itemCount: tasks.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (BuildContext context, int index) {
                        final TaskModel task = tasks[index];
                        final CourseModel? course = courseProvider
                            .getCourseById(task.courseId);
                        return TaskPriorityCard(
                          task: task,
                          course: course,
                          onToggleComplete: () =>
                              AppDialogs.toggleTaskCompletion(context, task),
                          onTap: () => _openTaskForm(task: task),
                          onEdit: () => _openTaskForm(task: task),
                          onDelete: () =>
                              AppDialogs.deleteTaskWithConfirm(context, task),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _CourseFilterChip extends StatelessWidget {
  const _CourseFilterChip({
    required this.courses,
    required this.selectedCourseId,
    required this.onSelected,
  });

  final List<CourseModel> courses;
  final int? selectedCourseId;
  final ValueChanged<int?> onSelected;

  @override
  Widget build(BuildContext context) {
    CourseModel? selectedCourse;
    for (final CourseModel c in courses) {
      if (c.id == selectedCourseId) {
        selectedCourse = c;
        break;
      }
    }

    return PopupMenuButton<int?>(
      tooltip: 'Filter mata kuliah',
      onSelected: (int? value) => onSelected(value == -1 ? null : value),
      itemBuilder: (BuildContext context) => <PopupMenuEntry<int?>>[
        const PopupMenuItem<int?>(
          value: -1,
          child: Text('Semua Mata Kuliah'),
        ),
        ...courses.map((CourseModel c) {
          return PopupMenuItem<int?>(
            value: c.id,
            child: Row(
              children: <Widget>[
                Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: Color(c.colorValue),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(c.name, overflow: TextOverflow.ellipsis),
                ),
              ],
            ),
          );
        }),
      ],
      child: Chip(
        avatar: const Icon(Icons.school_outlined, size: 16),
        label: Text(selectedCourse?.name ?? 'Semua Matkul'),
        backgroundColor: selectedCourse != null
            ? Color(selectedCourse.colorValue).withValues(alpha: 0.14)
            : null,
      ),
    );
  }
}
