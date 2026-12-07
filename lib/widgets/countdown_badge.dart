import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import '../core/utils/date_helper.dart';

/// Lencana hitung mundur otomatis menuju tenggat waktu tugas.
class CountdownBadge extends StatefulWidget {
  /// Membuat instance [CountdownBadge].
  const CountdownBadge({
    super.key,
    required this.deadline,
    this.isCompleted = false,
    this.compact = false,
  });

  /// Waktu tenggat tugas.
  final DateTime deadline;

  /// Menandakan apakah tugas sudah diselesaikan.
  final bool isCompleted;

  /// Jika `true`, menampilkan format ringkas (misal `3j 20m`).
  final bool compact;

  @override
  State<CountdownBadge> createState() => _CountdownBadgeState();
}

class _CountdownBadgeState extends State<CountdownBadge> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startTicker();
  }

  @override
  void didUpdateWidget(covariant CountdownBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isCompleted != widget.isCompleted) {
      if (widget.isCompleted) {
        _timer?.cancel();
        _timer = null;
      } else if (_timer == null) {
        _startTicker();
      }
    }
  }

  void _startTicker() {
    if (widget.isCompleted) {
      return;
    }
    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Brightness brightness = Theme.of(context).brightness;
    final bool isDark = brightness == Brightness.dark;

    if (widget.isCompleted) {
      final Color fg = isDark
          ? const Color(0xFF6EE7B7)
          : const Color(0xFF047857);
      final Color bg = isDark
          ? const Color(0xFF0D3326)
          : const Color(0xFFD1FAE5);
      return _BadgeContainer(
        foreground: fg,
        background: bg,
        icon: Icons.check_circle_outline_rounded,
        text: 'Selesai',
      );
    }

    final CountdownInfo info = DateHelper.formatCountdown(widget.deadline);
    late final Color fg;
    late final Color bg;
    late final IconData icon;

    if (info.isOverdue || info.isCritical) {
      fg = isDark ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C);
      bg = isDark ? const Color(0xFF45121B) : const Color(0xFFFEE2E2);
      icon = info.isOverdue
          ? Icons.warning_amber_rounded
          : Icons.timer_outlined;
    } else if (info.isSoon) {
      fg = isDark ? const Color(0xFFFCD34D) : const Color(0xFFB45309);
      bg = isDark ? const Color(0xFF3F2909) : const Color(0xFFFEF3C7);
      icon = Icons.schedule_rounded;
    } else {
      fg = isDark ? const Color(0xFF93C5FD) : AppColors.primarySeed;
      bg = isDark
          ? const Color(0xFF172554)
          : AppColors.primarySeed.withValues(alpha: 0.10);
      icon = Icons.hourglass_bottom_rounded;
    }

    return _BadgeContainer(
      foreground: fg,
      background: bg,
      icon: icon,
      text: widget.compact ? info.compactLabel : info.label,
    );
  }
}

class _BadgeContainer extends StatelessWidget {
  const _BadgeContainer({
    required this.foreground,
    required this.background,
    required this.icon,
    required this.text,
  });

  final Color foreground;
  final Color background;
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 14, color: foreground),
          const SizedBox(width: 5),
          Text(
            text,
            style: TextStyle(
              color: foreground,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
