import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import '../models/course_model.dart';

/// Kartu jadwal mata kuliah dengan blok waktu, ruang, dosen, dan status pengingat.
class ScheduleTile extends StatelessWidget {
  /// Membuat instance [ScheduleTile].
  const ScheduleTile({
    super.key,
    required this.course,
    this.isOngoing = false,
    this.isNext = false,
    this.pendingTaskCount = 0,
    this.onTap,
    this.onDelete,
    this.onToggleReminder,
  });

  /// Data mata kuliah yang ditampilkan.
  final CourseModel course;

  /// Menandakan kelas sedang berlangsung saat ini.
  final bool isOngoing;

  /// Menandakan kelas merupakan jadwal berikutnya hari ini.
  final bool isNext;

  /// Jumlah tugas aktif yang terhubung ke mata kuliah ini.
  final int pendingTaskCount;

  /// Callback ketika kartu diketuk (biasanya membuka halaman edit).
  final VoidCallback? onTap;

  /// Callback untuk menghapus mata kuliah.
  final VoidCallback? onDelete;

  /// Callback untuk mengaktifkan/menonaktifkan pengingat sebelum kelas.
  final ValueChanged<bool>? onToggleReminder;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final Color accentColor = Color(course.colorValue);

    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: isOngoing ? accentColor : colorScheme.outlineVariant,
          width: isOngoing ? 1.6 : 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Container(width: 6, color: accentColor),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      _TimeColumn(
                        startTime: course.startTimeFormatted,
                        endTime: course.endTimeFormatted,
                        accentColor: accentColor,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            if (isOngoing || isNext) ...<Widget>[
                              _LiveStatusChip(
                                isOngoing: isOngoing,
                                accentColor: accentColor,
                              ),
                              const SizedBox(height: 6),
                            ],
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Expanded(
                                  child: Text(
                                    course.name,
                                    style: theme.textTheme.titleMedium,
                                  ),
                                ),
                                if (onDelete != null || onTap != null)
                                  PopupMenuButton<String>(
                                    padding: EdgeInsets.zero,
                                    iconSize: 20,
                                    tooltip: 'Opsi mata kuliah',
                                    onSelected: (String value) {
                                      if (value == 'edit') {
                                        onTap?.call();
                                      } else if (value == 'delete') {
                                        onDelete?.call();
                                      }
                                    },
                                    itemBuilder: (BuildContext context) =>
                                        <PopupMenuEntry<String>>[
                                          if (onTap != null)
                                            const PopupMenuItem<String>(
                                              value: 'edit',
                                              child: Row(
                                                children: <Widget>[
                                                  Icon(
                                                    Icons.edit_outlined,
                                                    size: 18,
                                                  ),
                                                  SizedBox(width: 10),
                                                  Text('Edit Jadwal'),
                                                ],
                                              ),
                                            ),
                                          if (onDelete != null)
                                            PopupMenuItem<String>(
                                              value: 'delete',
                                              child: Row(
                                                children: <Widget>[
                                                  Icon(
                                                    Icons
                                                        .delete_outline_rounded,
                                                    size: 18,
                                                    color: colorScheme.error,
                                                  ),
                                                  const SizedBox(width: 10),
                                                  Text(
                                                    'Hapus Jadwal',
                                                    style: TextStyle(
                                                      color: colorScheme.error,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                        ],
                                  ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: <Widget>[
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: accentColor.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    course.classCode,
                                    style: TextStyle(
                                      color: accentColor,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                if (pendingTaskCount > 0)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: colorScheme.surfaceContainerLow,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      '$pendingTaskCount tugas aktif',
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            _InfoRow(
                              icon: Icons.location_on_outlined,
                              text: course.room,
                            ),
                            const SizedBox(height: 4),
                            _InfoRow(
                              icon: Icons.person_outline_rounded,
                              text: course.lecturer,
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: <Widget>[
                                Icon(
                                  course.reminderEnabled
                                      ? Icons.notifications_active_outlined
                                      : Icons.notifications_off_outlined,
                                  size: 15,
                                  color: course.reminderEnabled
                                      ? accentColor
                                      : theme.textTheme.bodySmall?.color,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    course.reminderEnabled
                                        ? 'Pengingat ${course.reminderMinutesBefore} mnt sebelum masuk'
                                        : 'Pengingat kelas nonaktif',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: course.reminderEnabled
                                          ? accentColor
                                          : null,
                                    ),
                                  ),
                                ),
                                if (onToggleReminder != null)
                                  Switch.adaptive(
                                    value: course.reminderEnabled,
                                    onChanged: onToggleReminder,
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TimeColumn extends StatelessWidget {
  const _TimeColumn({
    required this.startTime,
    required this.endTime,
    required this.accentColor,
  });

  final String startTime;
  final String endTime;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        Text(
          startTime,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w800,
            color: accentColor,
          ),
        ),
        Container(
          width: 2,
          height: 22,
          margin: const EdgeInsets.symmetric(vertical: 4),
          decoration: BoxDecoration(
            color: accentColor.withValues(alpha: 0.30),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        Text(
          endTime,
          style: theme.textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _LiveStatusChip extends StatelessWidget {
  const _LiveStatusChip({required this.isOngoing, required this.accentColor});

  final bool isOngoing;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final Color color = isOngoing ? AppColors.success : accentColor;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            isOngoing ? 'Sedang Berlangsung' : 'Kelas Berikutnya',
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Row(
      children: <Widget>[
        Icon(icon, size: 15, color: theme.textTheme.bodySmall?.color),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall,
          ),
        ),
      ],
    );
  }
}
