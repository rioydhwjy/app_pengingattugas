import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import '../providers/task_provider.dart';

/// Kartu ringkasan progres penyelesaian tugas harian dan mingguan di Beranda.
class ProgressSummaryCard extends StatelessWidget {
  /// Membuat instance [ProgressSummaryCard].
  const ProgressSummaryCard({
    super.key,
    required this.dailyProgress,
    required this.weeklyProgress,
    required this.pendingCount,
    required this.overdueCount,
  });

  /// Progres tugas hari ini.
  final TaskProgressSummary dailyProgress;

  /// Progres tugas minggu berjalan.
  final TaskProgressSummary weeklyProgress;

  /// Total tugas belum selesai.
  final int pendingCount;

  /// Total tugas yang telah melewati tenggat.
  final int overdueCount;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: colorScheme.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.insights_rounded,
                    size: 18,
                    color: colorScheme.primary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Progres Penyelesaian Tugas',
                        style: theme.textTheme.titleMedium,
                      ),
                      Text(
                        '$pendingCount tugas aktif'
                        '${overdueCount > 0 ? ' • $overdueCount terlambat' : ''}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: overdueCount > 0 ? colorScheme.error : null,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _ProgressMetricRow(
              title: 'Target Hari Ini',
              summary: dailyProgress,
              color: colorScheme.primary,
              emptyMessage: 'Tidak ada tenggat hari ini',
            ),
            const SizedBox(height: 14),
            _ProgressMetricRow(
              title: 'Target Minggu Ini',
              summary: weeklyProgress,
              color: AppColors.secondaryAccent,
              emptyMessage: 'Belum ada tugas minggu ini',
            ),
          ],
        ),
      ),
    );
  }
}

class _ProgressMetricRow extends StatelessWidget {
  const _ProgressMetricRow({
    required this.title,
    required this.summary,
    required this.color,
    required this.emptyMessage,
  });

  final String title;
  final TaskProgressSummary summary;
  final Color color;
  final String emptyMessage;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool hasItems = summary.totalCount > 0;
    final String countText = hasItems
        ? '${summary.completedCount}/${summary.totalCount} (${summary.percentage}%)'
        : emptyMessage;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text(
              title,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
                color: theme.colorScheme.onSurface,
              ),
            ),
            Text(
              countText,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: hasItems ? color : null,
              ),
            ),
          ],
        ),
        const SizedBox(height: 7),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: hasItems ? summary.progressRatio : 0.0,
            minHeight: 8,
            backgroundColor: color.withValues(alpha: 0.14),
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}
