import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_colors.dart';
import '../core/utils/app_constants.dart';
import '../core/utils/date_helper.dart';
import '../models/course_model.dart';
import '../providers/course_provider.dart';
import '../providers/settings_provider.dart';

/// Halaman formulir untuk menambah atau mengedit jadwal mata kuliah.
class CourseFormScreen extends StatefulWidget {
  /// Membuat instance [CourseFormScreen].
  const CourseFormScreen({
    super.key,
    this.course,
    this.initialDay,
  });

  /// Mata kuliah yang sedang diedit (`null` untuk mode tambah baru).
  final CourseModel? course;

  /// Hari awal terpilih untuk mode tambah baru (`1` = Senin .. `6` = Sabtu).
  final int? initialDay;

  @override
  State<CourseFormScreen> createState() => _CourseFormScreenState();
}

class _CourseFormScreenState extends State<CourseFormScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;
  late final TextEditingController _codeController;
  late final TextEditingController _lecturerController;
  late final TextEditingController _roomController;

  late int _dayOfWeek;
  late TimeOfDay _startTime;
  late TimeOfDay _endTime;
  late int _colorValue;
  late bool _reminderEnabled;
  late int _reminderMinutesBefore;
  bool _isSaving = false;

  bool get _isEditing => widget.course != null;

  @override
  void initState() {
    super.initState();
    final CourseModel? existing = widget.course;
    final SettingsProvider settings = context.read<SettingsProvider>();

    _nameController = TextEditingController(text: existing?.name ?? '');
    _codeController = TextEditingController(text: existing?.classCode ?? '');
    _lecturerController = TextEditingController(text: existing?.lecturer ?? '');
    _roomController = TextEditingController(text: existing?.room ?? '');

    _dayOfWeek =
        existing?.dayOfWeek ??
        (widget.initialDay ?? context.read<CourseProvider>().selectedDay)
            .clamp(DateTime.monday, DateTime.saturday);
    _startTime = existing != null
        ? DateHelper.minutesToTimeOfDay(existing.startMinutes)
        : const TimeOfDay(hour: 8, minute: 0);
    _endTime = existing != null
        ? DateHelper.minutesToTimeOfDay(existing.endMinutes)
        : const TimeOfDay(hour: 9, minute: 40);
    _colorValue = existing?.colorValue ?? AppColors.coursePalette.first.toARGB32();
    _reminderEnabled = existing?.reminderEnabled ?? true;
    _reminderMinutesBefore =
        existing?.reminderMinutesBefore ?? settings.defaultCourseReminderMinutes;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _codeController.dispose();
    _lecturerController.dispose();
    _roomController.dispose();
    super.dispose();
  }

  Future<void> _pickTime({required bool isStart}) async {
    final TimeOfDay initial = isStart ? _startTime : _endTime;
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: initial,
      helpText: isStart ? 'Pilih Jam Mulai' : 'Pilih Jam Selesai',
      builder: (BuildContext context, Widget? child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
    if (picked == null) {
      return;
    }

    setState(() {
      if (isStart) {
        _startTime = picked;
        final int startMins = DateHelper.timeOfDayToMinutes(picked);
        final int endMins = DateHelper.timeOfDayToMinutes(_endTime);
        if (endMins <= startMins) {
          final int nextEnd = (startMins + 100).clamp(0, 1439);
          _endTime = DateHelper.minutesToTimeOfDay(nextEnd);
        }
      } else {
        _endTime = picked;
      }
    });
  }

  Future<void> _saveCourse() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final int startMins = DateHelper.timeOfDayToMinutes(_startTime);
    final int endMins = DateHelper.timeOfDayToMinutes(_endTime);
    if (endMins <= startMins) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Jam selesai harus lebih lambat daripada jam mulai.'),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final CourseProvider courseProvider = context.read<CourseProvider>();
      final SettingsProvider settingsProvider =
          context.read<SettingsProvider>();

      final CourseModel payload = CourseModel(
        id: widget.course?.id,
        name: _nameController.text.trim(),
        classCode: _codeController.text.trim(),
        lecturer: _lecturerController.text.trim(),
        room: _roomController.text.trim(),
        dayOfWeek: _dayOfWeek,
        startMinutes: startMins,
        endMinutes: endMins,
        colorValue: _colorValue,
        reminderEnabled: _reminderEnabled,
        reminderMinutesBefore: _reminderMinutesBefore,
        createdAt: widget.course?.createdAt ?? DateTime.now(),
      );

      if (_isEditing) {
        await courseProvider.updateCourse(payload);
      } else {
        await courseProvider.addCourse(payload);
      }
      await settingsProvider.refreshNotificationState();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isEditing
                ? 'Jadwal "${payload.name}" berhasil diperbarui.'
                : 'Jadwal "${payload.name}" berhasil ditambahkan.',
          ),
        ),
      );
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menyimpan jadwal: $error')),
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
    final Color selectedColor = Color(_colorValue);

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit Jadwal Kuliah' : 'Tambah Jadwal Kuliah'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: <Widget>[
            // Pratinjau identitas warna kartu
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: selectedColor.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: selectedColor.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 6,
                    height: 38,
                    decoration: BoxDecoration(
                      color: selectedColor,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          _nameController.text.trim().isEmpty
                              ? 'Pratinjau Kartu Mata Kuliah'
                              : _nameController.text.trim(),
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: selectedColor,
                          ),
                        ),
                        Text(
                          '${DateHelper.dayName(_dayOfWeek)} • '
                          '${DateHelper.formatTimeOfDay(_startTime)} - '
                          '${DateHelper.formatTimeOfDay(_endTime)}',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            TextFormField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Nama Mata Kuliah',
                hintText: 'Contoh: Pemrograman Mobile',
                prefixIcon: Icon(Icons.book_outlined),
              ),
              onChanged: (_) => setState(() {}),
              validator: (String? value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Nama mata kuliah wajib diisi';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextFormField(
                    controller: _codeController,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(
                      labelText: 'Kode Kelas',
                      hintText: 'Contoh: IF-302 / A',
                      prefixIcon: Icon(Icons.tag_rounded),
                    ),
                    validator: (String? value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Wajib diisi';
                      }
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _roomController,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Ruang / Gedung',
                      hintText: 'Contoh: Lab R.304',
                      prefixIcon: Icon(Icons.meeting_room_outlined),
                    ),
                    validator: (String? value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Wajib diisi';
                      }
                      return null;
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _lecturerController,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Nama Dosen Pengampu',
                hintText: 'Contoh: Dr. Budi Santoso, M.Kom.',
                prefixIcon: Icon(Icons.person_outline_rounded),
              ),
              validator: (String? value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Nama dosen wajib diisi';
                }
                return null;
              },
            ),
            const SizedBox(height: 20),
            Text('Hari Kuliah', style: theme.textTheme.titleMedium),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: AppConstants.lectureDays.map((int day) {
                final bool selected = day == _dayOfWeek;
                return ChoiceChip(
                  label: Text(DateHelper.dayName(day)),
                  selected: selected,
                  onSelected: (_) => setState(() => _dayOfWeek = day),
                );
              }).toList(),
            ),
            const SizedBox(height: 20),
            Text('Waktu Perkuliahan', style: theme.textTheme.titleMedium),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: _TimePickerBox(
                    label: 'Jam Mulai',
                    time: _startTime,
                    onTap: () => _pickTime(isStart: true),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _TimePickerBox(
                    label: 'Jam Selesai',
                    time: _endTime,
                    onTap: () => _pickTime(isStart: false),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Text('Warna Identitas Kartu', style: theme.textTheme.titleMedium),
            const SizedBox(height: 10),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: AppColors.coursePalette.map((Color color) {
                final int argb = color.toARGB32();
                final bool selected = argb == _colorValue;
                return GestureDetector(
                  onTap: () => setState(() => _colorValue = argb),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: selected
                            ? colorScheme.onSurface
                            : Colors.transparent,
                        width: 2.5,
                      ),
                      boxShadow: selected
                          ? <BoxShadow>[
                              BoxShadow(
                                color: color.withValues(alpha: 0.40),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ]
                          : null,
                    ),
                    child: selected
                        ? const Icon(
                            Icons.check_rounded,
                            color: Colors.white,
                            size: 20,
                          )
                        : null,
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 22),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Pengingat Sebelum Kelas',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: const Text(
                        'Kirim notifikasi otomatis setiap minggu sebelum jam masuk.',
                      ),
                      value: _reminderEnabled,
                      onChanged: (bool value) =>
                          setState(() => _reminderEnabled = value),
                    ),
                    if (_reminderEnabled) ...<Widget>[
                      const Divider(height: 20),
                      Text(
                        'Waktu Pengingat',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: AppConstants.courseReminderMinuteOptions.map((
                          int mins,
                        ) {
                          return ChoiceChip(
                            label: Text('$mins menit'),
                            selected: _reminderMinutesBefore == mins,
                            onSelected: (_) =>
                                setState(() => _reminderMinutesBefore = mins),
                          );
                        }).toList(),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _isSaving ? null : _saveCourse,
              icon: _isSaving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_rounded),
              label: Text(
                _isEditing ? 'Simpan Perubahan Jadwal' : 'Simpan Jadwal Kuliah',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TimePickerBox extends StatelessWidget {
  const _TimePickerBox({
    required this.label,
    required this.time,
    required this.onTap,
  });

  final String label;
  final TimeOfDay time;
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
            Icon(
              Icons.access_time_rounded,
              size: 20,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(label, style: theme.textTheme.bodySmall),
                Text(
                  DateHelper.formatTimeOfDay(time),
                  style: theme.textTheme.titleMedium,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
