import 'package:material_ui/material_ui.dart';

import '../../models/task_model.dart';

/// Pasangan warna kontras tinggi untuk membedakan tingkat prioritas tugas.
class PriorityColorPalette {
  /// Membuat instance [PriorityColorPalette].
  const PriorityColorPalette({
    required this.foreground,
    required this.background,
    required this.border,
  });

  /// Warna utama teks, ikon, dan indikator garis tepi.
  final Color foreground;

  /// Warna latar lembut untuk badge dan highlight kartu.
  final Color background;

  /// Warna border tipis untuk badge dan container prioritas.
  final Color border;
}

/// Palet warna desain Material Design 3 untuk aplikasi TugasTrack.
class AppColors {
  AppColors._();

  // Warna merek utama
  static const Color primarySeed = Color(0xFF2563EB);
  static const Color secondaryAccent = Color(0xFF0D9488);
  static const Color tertiaryAccent = Color(0xFF7C3AED);

  // Latar & permukaan (Light)
  static const Color lightBackground = Color(0xFFF5F7FB);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceSubtle = Color(0xFFEEF2F7);
  static const Color lightOutline = Color(0xFFE2E8F0);
  static const Color lightTextPrimary = Color(0xFF0F172A);
  static const Color lightTextSecondary = Color(0xFF475569);

  // Latar & permukaan (Dark)
  static const Color darkBackground = Color(0xFF0B1120);
  static const Color darkSurface = Color(0xFF141E33);
  static const Color darkSurfaceSubtle = Color(0xFF1E293B);
  static const Color darkOutline = Color(0xFF293548);
  static const Color darkTextPrimary = Color(0xFFF8FAFC);
  static const Color darkTextSecondary = Color(0xFF94A3B8);

  // Warna semantik status
  static const Color success = Color(0xFF059669);
  static const Color warning = Color(0xFFD97706);
  static const Color danger = Color(0xFFDC2626);
  static const Color info = Color(0xFF2563EB);

  /// Daftar pilihan warna identitas kartu mata kuliah.
  static const List<Color> coursePalette = <Color>[
    Color(0xFF2563EB), // Cobalt Blue
    Color(0xFF4F46E5), // Indigo
    Color(0xFF0D9488), // Teal
    Color(0xFF059669), // Emerald
    Color(0xFFD97706), // Amber
    Color(0xFFE11D48), // Rose
    Color(0xFF7C3AED), // Violet
    Color(0xFF0284C7), // Sky Blue
  ];

  /// Mengembalikan palet warna dengan kontras terukur untuk [priority]
  /// berdasarkan [brightness] tema aktif.
  static PriorityColorPalette priorityPalette(
    TaskPriority priority,
    Brightness brightness,
  ) {
    final bool isDark = brightness == Brightness.dark;
    switch (priority) {
      case TaskPriority.tinggi:
        return isDark
            ? const PriorityColorPalette(
                foreground: Color(0xFFFCA5A5),
                background: Color(0xFF45121B),
                border: Color(0xFF991B1B),
              )
            : const PriorityColorPalette(
                foreground: Color(0xFFB91C1C),
                background: Color(0xFFFEE2E2),
                border: Color(0xFFFCA5A5),
              );
      case TaskPriority.sedang:
        return isDark
            ? const PriorityColorPalette(
                foreground: Color(0xFFFCD34D),
                background: Color(0xFF3F2909),
                border: Color(0xFF92400E),
              )
            : const PriorityColorPalette(
                foreground: Color(0xFFB45309),
                background: Color(0xFFFEF3C7),
                border: Color(0xFFFCD34D),
              );
      case TaskPriority.rendah:
        return isDark
            ? const PriorityColorPalette(
                foreground: Color(0xFF6EE7B7),
                background: Color(0xFF0D3326),
                border: Color(0xFF065F46),
              )
            : const PriorityColorPalette(
                foreground: Color(0xFF047857),
                background: Color(0xFFD1FAE5),
                border: Color(0xFF6EE7B7),
              );
    }
  }
}
