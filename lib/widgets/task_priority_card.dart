import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import '../core/utils/app_constants.dart';
import '../core/utils/date_helper.dart';
import '../models/course_model.dart';
import '../models/task_model.dart';
import 'countdown_badge.dart';

/// Kartu tugas dengan indikator warna prioritas kontras tinggi,
/// kategori, mata kuliah terkait, dan hitung mundur tenggat waktu.
class TaskPriorityCard extends StatelessWidget {
  /// Membuat instance [TaskPriorityCard].
  const TaskPriorityCard({
    super.key,
    required this.task,
    this.course,
    required this.onToggleComplete,
    this.onTap,
    this.onEdit,
    this.onDelete,
  });

  /// Data tugas yang ditampilkan.
  final TaskModel task;

  /// Data mata kuliah terkait jika ada.
  final CourseModel? course;

  /// Callback ketika tombol selesai ditekan.
  final VoidCallback onToggleComplete;

  /// Callback ketika kartu diketuk.
  final VoidCallback? onTap;

  /// Callback untuk aksi edit dari menu opsi.
  final VoidCallback? onEdit;

  /// Callback untuk aksi hapus dari menu opsi.
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final PriorityColorPalette palette = AppColors.priorityPalette(
      task.priority,
      theme.brightness,
    );
    final Color stripeColor = task.isCompleted
        ? colorScheme.outlineVariant
        : palette.foreground;
    final Color courseColor = course != null
        ? Color(course!.colorValue)
        : colorScheme.secondary;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap ?? onEdit,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Container(width: 5, color: stripeColor),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          _CompletionButton(
                            isCompleted: task.isCompleted,
                            activeColor: palette.foreground,
                            onPressed: onToggleComplete,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Expanded(
                                      child: Text(
                                        task.title,
                                        style: theme.textTheme.titleMedium
                                            ?.copyWith(
                                              decoration: task.isCompleted
                                                  ? TextDecoration.lineThrough
                                                  : null,
                                              color: task.isCompleted
                                                  ? theme
                                                        .textTheme
                                                        .bodyMedium
                                                        ?.color
                                                  : null,
                                            ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    _PriorityPill(
                                      priority: task.priority,
                                      palette: palette,
                                    ),
                                  ],
                                ),
                                if (task.description.trim().isNotEmpty) ...<Widget>[
                                  const SizedBox(height: 4),
                                  Text(
                                    task.description.trim(),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ],
                            ),
                          ),
                          if (onEdit != null || onDelete != null)
                            _CardActionMenu(
                              isCompleted: task.isCompleted,
                              onToggleComplete: onToggleComplete,
                              onEdit: onEdit,
                              onDelete: onDelete,
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          _MetadataChip(
                            icon: AppConstants.categoryIcon(task.category),
                            label: task.category.label,
                            color: colorScheme.onSurfaceVariant,
                            background: colorScheme.surfaceContainerLow,
                          ),
                          _CourseBadge(
                            label: course?.name ?? 'Umum',
                            color: courseColor,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: <Widget>[
                          Icon(
                            Icons.event_outlined,
                            size: 14,
                            color: theme.textTheme.bodySmall?.color,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              DateHelper.formatDateTime(task.deadline),
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          CountdownBadge(
                            deadline: task.deadline,
                            isCompleted: task.isCompleted,
                          ),
                        ],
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

class _CompletionButton extends StatelessWidget {
  const _CompletionButton({
    required this.isCompleted,
    required this.activeColor,
    required this.onPressed,
  });

  final bool isCompleted;
  final Color activeColor;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return InkResponse(
      onTap: onPressed,
      radius: 22,
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isCompleted ? AppColors.success : Colors.transparent,
            border: Border.all(
              color: isCompleted ? AppColors.success : activeColor,
              width: 2,
            ),
          ),
          child: isCompleted
              ? const Icon(Icons.check_rounded, size: 15, color: Colors.white)
              : null,
        ),
      ),
    );
  }
}

class _PriorityPill extends StatelessWidget {
  const _PriorityPill({required this.priority, required this.palette});

  final TaskPriority priority;
  final PriorityColorPalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: palette.background,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            AppConstants.priorityIcon(priority),
            size: 12,
            color: palette.foreground,
          ),
          const SizedBox(width: 3),
          Text(
            priority.shortLabel,
            style: TextStyle(
              color: palette.foreground,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetadataChip extends StatelessWidget {
  const _MetadataChip({
    required this.icon,
    required this.label,
    required this.color,
    required this.background,
  });

  final IconData icon;
  final String label;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _CourseBadge extends StatelessWidget {
  const _CourseBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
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
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 160),
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CardActionMenu extends StatelessWidget {
  const _CardActionMenu({
    required this.isCompleted,
    required this.onToggleComplete,
    this.onEdit,
    this.onDelete,
  });

  final bool isCompleted;
  final VoidCallback onToggleComplete;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      padding: EdgeInsets.zero,
      iconSize: 20,
      tooltip: 'Opsi tugas',
      onSelected: (String value) {
        if (value == 'toggle') {
          onToggleComplete();
        } else if (value == 'edit') {
          onEdit?.call();
        } else if (value == 'delete') {
          onDelete?.call();
        }
      },
      itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
        PopupMenuItem<String>(
          value: 'toggle',
          child: Row(
            children: <Widget>[
              Icon(
                isCompleted ? Icons.undo_rounded : Icons.check_circle_outline,
                size: 18,
              ),
              const SizedBox(width: 10),
              Text(isCompleted ? 'Tandai Belum Selesai' : 'Tandai Selesai'),
            ],
          ),
        ),
        if (onEdit != null)
          const PopupMenuItem<String>(
            value: 'edit',
            child: Row(
              children: <Widget>[
                Icon(Icons.edit_outlined, size: 18),
                SizedBox(width: 10),
                Text('Edit Tugas'),
              ],
            ),
          ),
        if (onDelete != null)
          PopupMenuItem<String>(
            value: 'delete',
            child: Row(
              children: <Widget>[
                Icon(
                  Icons.delete_outline_rounded,
                  size: 18,
                  color: Theme.of(context).colorScheme.error,
                ),
                const SizedBox(width: 10),
                Text(
                  'Hapus Tugas',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
