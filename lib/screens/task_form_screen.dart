import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_colors.dart';
import '../core/utils/app_constants.dart';
import '../core/utils/date_helper.dart';
import '../core/utils/priority_calculator.dart';
import '../models/course_model.dart';
import '../models/task_model.dart';
import '../providers/course_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/task_provider.dart';
import 'course_form_screen.dart';

/// Halaman formulir untuk menambah atau mengedit tenggat tugas & tingkat prioritas.
class TaskFormScreen extends StatefulWidget {
  /// Membuat instance [TaskFormScreen].
  const TaskFormScreen({
    super.key,
    this.task,
    this.initialCourseId,
  });

  /// Data tugas yang sedang diedit (`null` untuk mode tambah baru).
  final TaskModel? task;

  /// ID mata kuliah awal jika dibuka dari konteks mata kuliah tertentu.
  final int? initialCourseId;

  @override
  State<TaskFormScreen> createState() => _TaskFormScreenState();
}

class _TaskFormScreenState extends State<TaskFormScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  late final TextEditingController _titleController;
  late final TextEditingController _descController;

  int? _selectedCourseId;
  late TaskCategory _category;
  late TaskPriority _priority;
  late DateTime _deadlineDate;
  late TimeOfDay _deadlineTime;
  bool _isSaving = false;

  bool get _isEditing => widget.task != null;

  @override
  void initState() {
    super.initState();
    final TaskModel? existing = widget.task;
    final List<CourseModel> courses = context.read<CourseProvider>().courses;

    _titleController = TextEditingController(text: existing?.title ?? '');
    _descController = TextEditingController(text: existing?.description ?? '');

    if (existing != null) {
      _selectedCourseId = existing.courseId;
    } else if (widget.initialCourseId != null) {
      _selectedCourseId = widget.initialCourseId;
    } else if (courses.isNotEmpty) {
      _selectedCourseId = courses.first.id;
    }

    _category = existing?.category ?? TaskCategory.individu;
    _priority = existing?.priority ?? TaskPriority.sedang;

    final DateTime defaultDeadline = DateTime.now().add(
      const Duration(days: 1),
    );
    final DateTime initialDeadline =
        existing?.deadline ??
        DateTime(
          defaultDeadline.year,
          defaultDeadline.month,
          defaultDeadline.day,
          23,
          59,
        );

    _deadlineDate = DateTime(
      initialDeadline.year,
      initialDeadline.month,
      initialDeadline.day,
    );
    _deadlineTime = TimeOfDay(
      hour: initialDeadline.hour,
      minute: initialDeadline.minute,
    );
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    super.dispose();
  }

  DateTime get _combinedDeadline => DateTime(
    _deadlineDate.year,
    _deadlineDate.month,
    _deadlineDate.day,
    _deadlineTime.hour,
    _deadlineTime.minute,
  );

  Future<void> _pickDate() async {
    final DateTime now = DateTime.now();
    final DateTime firstDate = DateTime(now.year - 1);
    final DateTime lastDate = DateTime(now.year + 3);
    final DateTime initialDate = _deadlineDate.isBefore(firstDate)
        ? firstDate
        : _deadlineDate;

    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
      locale: const Locale('id', 'ID'),
      helpText: 'Pilih Tanggal Tenggat',
    );
    if (picked != null) {
      setState(() => _deadlineDate = picked);
    }
  }

  Future<void> _pickTime() async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: _deadlineTime,
      helpText: 'Pilih Jam Tenggat',
      builder: (BuildContext context, Widget? child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
    if (picked != null) {
      setState(() => _deadlineTime = picked);
    }
  }

  void _applyDeadlinePreset(int daysAhead) {
    final DateTime target = DateTime.now().add(Duration(days: daysAhead));
    setState(() {
      _deadlineDate = DateTime(target.year, target.month, target.day);
      _deadlineTime = const TimeOfDay(hour: 23, minute: 59);
    });
  }

  Future<void> _openQuickAddCourse() async {
    final bool? created = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (BuildContext context) => const CourseFormScreen(),
      ),
    );
    if (created == true && mounted) {
      final List<CourseModel> updatedCourses =
          context.read<CourseProvider>().courses;
      if (updatedCourses.isNotEmpty) {
        setState(() => _selectedCourseId = updatedCourses.last.id);
      }
    }
  }

  Future<void> _saveTask() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() => _isSaving = true);
    try {
      final CourseProvider courseProvider = context.read<CourseProvider>();
      final TaskProvider taskProvider = context.read<TaskProvider>();
      final SettingsProvider settingsProvider =
          context.read<SettingsProvider>();

      final CourseModel? linkedCourse = courseProvider.getCourseById(
        _selectedCourseId,
      );

      final TaskModel payload = TaskModel(
        id: widget.task?.id,
        courseId: _selectedCourseId,
        title: _titleController.text.trim(),
        description: _descController.text.trim(),
        category: _category,
        deadline: _combinedDeadline,
        priority: _priority,
        isCompleted: widget.task?.isCompleted ?? false,
        completedAt: widget.task?.completedAt,
        createdAt: widget.task?.createdAt ?? DateTime.now(),
      );

      if (_isEditing) {
        await taskProvider.updateTask(
          payload,
          courseName: linkedCourse?.name,
        );
      } else {
        await taskProvider.addTask(
          payload,
          courseName: linkedCourse?.name,
        );
      }
      await settingsProvider.refreshNotificationState();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isEditing
                ? 'Tugas "${payload.title}" diperbarui & pengingat disinkronkan.'
                : 'Tugas "${payload.title}" disimpan dengan pengingat ${_priority.shortLabel}.',
          ),
        ),
      );
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menyimpan tugas: $error')),
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final List<CourseModel> courses = context.watch<CourseProvider>().courses;

    final int? effectiveCourseId =
        courses.any((CourseModel c) => c.id == _selectedCourseId)
        ? _selectedCourseId
        : null;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit Tugas' : 'Tambah Tugas Baru'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: <Widget>[
            TextFormField(
              controller: _titleController,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Judul Tugas',
                hintText: 'Contoh: Laporan Praktikum Basis Data Modul 4',
                prefixIcon: Icon(Icons.assignment_outlined),
              ),
              validator: (String? value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Judul tugas wajib diisi';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _descController,
              maxLines: 3,
              minLines: 2,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Deskripsi Singkat (Opsional)',
                hintText: 'Catatan format pengumpulan, link LMS, atau ketentuan',
                alignLabelWithHint: true,
                prefixIcon: Icon(Icons.notes_rounded),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Text('Mata Kuliah Terkait', style: theme.textTheme.titleMedium),
                TextButton.icon(
                  onPressed: _openQuickAddCourse,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Tambah Matkul'),
                ),
              ],
            ),
            const SizedBox(height: 6),
            DropdownButtonFormField<int?>(
              initialValue: effectiveCourseId,
              isExpanded: true,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.school_outlined),
              ),
              items: <DropdownMenuItem<int?>>[
                const DropdownMenuItem<int?>(
                  value: null,
                  child: Text('Umum (Tanpa Mata Kuliah)'),
                ),
                ...courses.map((CourseModel course) {
                  return DropdownMenuItem<int?>(
                    value: course.id,
                    child: Row(
                      children: <Widget>[
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: Color(course.colorValue),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${course.name} (${course.classCode})',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
              onChanged: (int? value) =>
                  setState(() => _selectedCourseId = value),
            ),
            const SizedBox(height: 20),
            Text('Kategori Tugas', style: theme.textTheme.titleMedium),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: TaskCategory.values.map((TaskCategory cat) {
                final bool selected = cat == _category;
                return ChoiceChip(
                  avatar: Icon(
                    AppConstants.categoryIcon(cat),
                    size: 16,
                    color: selected
                        ? colorScheme.primary
                        : colorScheme.onSurfaceVariant,
                  ),
                  label: Text(cat.label),
                  selected: selected,
                  onSelected: (_) => setState(() => _category = cat),
                );
              }).toList(),
            ),
            const SizedBox(height: 20),
            Text('Tenggat Waktu (Deadline)', style: theme.textTheme.titleMedium),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  flex: 3,
                  child: _DeadlineSelectorBox(
                    icon: Icons.calendar_today_rounded,
                    label: 'Tanggal',
                    value: DateHelper.formatShortDate(_deadlineDate),
                    onTap: _pickDate,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: _DeadlineSelectorBox(
                    icon: Icons.access_time_rounded,
                    label: 'Jam',
                    value: DateHelper.formatTimeOfDay(_deadlineTime),
                    onTap: _pickTime,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                ActionChip(
                  label: const Text('Hari Ini 23:59'),
                  onPressed: () => _applyDeadlinePreset(0),
                ),
                ActionChip(
                  label: const Text('Besok 23:59'),
                  onPressed: () => _applyDeadlinePreset(1),
                ),
                ActionChip(
                  label: const Text('3 Hari Lagi'),
                  onPressed: () => _applyDeadlinePreset(3),
                ),
                ActionChip(
                  label: const Text('7 Hari Lagi'),
                  onPressed: () => _applyDeadlinePreset(7),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Text('Tingkat Prioritas', style: theme.textTheme.titleMedium),
            const SizedBox(height: 10),
            ...TaskPriority.values.map((TaskPriority priority) {
              final PriorityColorPalette palette = AppColors.priorityPalette(
                priority,
                theme.brightness,
              );
              final bool selected = _priority == priority;
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: InkWell(
                  onTap: () => setState(() => _priority = priority),
                  borderRadius: BorderRadius.circular(16),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: selected ? palette.background : colorScheme.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: selected
                            ? palette.foreground
                            : colorScheme.outlineVariant,
                        width: selected ? 1.8 : 1,
                      ),
                    ),
                    child: Row(
                      children: <Widget>[
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: palette.background,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: palette.border),
                          ),
                          child: Icon(
                            AppConstants.priorityIcon(priority),
                            color: palette.foreground,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                priority.label,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: selected ? palette.foreground : null,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                PriorityCalculator.reminderScheduleSummary(
                                  priority,
                                ),
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          selected
                              ? Icons.radio_button_checked_rounded
                              : Icons.radio_button_off_rounded,
                          color: selected
                              ? palette.foreground
                              : colorScheme.outline,
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _isSaving ? null : _saveTask,
              icon: _isSaving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_rounded),
              label: Text(
                _isEditing ? 'Simpan Perubahan Tugas' : 'Simpan Tugas & Pengingat',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DeadlineSelectorBox extends StatelessWidget {
  const _DeadlineSelectorBox({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: theme.colorScheme.outlineVariant),
        ),
        child: Row(
          children: <Widget>[
            Icon(icon, size: 19, color: theme.colorScheme.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(label, style: theme.textTheme.bodySmall),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
