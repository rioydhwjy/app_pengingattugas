/// Tingkat prioritas tugas yang menentukan pembeda warna, urutan, dan tier pengingat.
enum TaskPriority {
  /// Prioritas tertinggi/mendesak: pengingat H-1 hari, H-3 jam, dan H-30 menit.
  tinggi(
    storageValue: 'tinggi',
    label: 'Tinggi / Urgent',
    shortLabel: 'Tinggi',
    sortWeight: 0,
    reminderOffsets: <Duration>[
      Duration(days: 1),
      Duration(hours: 3),
      Duration(minutes: 30),
    ],
  ),

  /// Prioritas menengah: pengingat H-1 hari dan H-2 jam.
  sedang(
    storageValue: 'sedang',
    label: 'Sedang',
    shortLabel: 'Sedang',
    sortWeight: 1,
    reminderOffsets: <Duration>[
      Duration(days: 1),
      Duration(hours: 2),
    ],
  ),

  /// Prioritas rendah: pengingat H-3 jam sebelum tenggat.
  rendah(
    storageValue: 'rendah',
    label: 'Rendah',
    shortLabel: 'Rendah',
    sortWeight: 2,
    reminderOffsets: <Duration>[
      Duration(hours: 3),
    ],
  );

  const TaskPriority({
    required this.storageValue,
    required this.label,
    required this.shortLabel,
    required this.sortWeight,
    required this.reminderOffsets,
  });

  /// Nilai string yang disimpan ke SQLite.
  final String storageValue;

  /// Label lengkap untuk tampilan formulir dan dialog.
  final String label;

  /// Label ringkas untuk badge dan chip filter.
  final String shortLabel;

  /// Bobot penyortiran (lebih kecil berarti prioritas lebih tinggi).
  final int sortWeight;

  /// Daftar jarak waktu pengingat bertingkat sebelum tenggat tugas.
  final List<Duration> reminderOffsets;

  /// Mengonversi nilai string dari database menjadi [TaskPriority].
  static TaskPriority fromString(String? value) {
    return TaskPriority.values.firstWhere(
      (TaskPriority item) => item.storageValue == value,
      orElse: () => TaskPriority.sedang,
    );
  }
}

/// Kategori tugas akademik pada TugasTrack.
enum TaskCategory {
  individu(storageValue: 'individu', label: 'Individu'),
  kelompok(storageValue: 'kelompok', label: 'Kelompok'),
  praktikum(storageValue: 'praktikum', label: 'Praktikum'),
  kuis(storageValue: 'kuis', label: 'Kuis'),
  proyekUjian(storageValue: 'proyek_ujian', label: 'Proyek / Ujian');

  const TaskCategory({
    required this.storageValue,
    required this.label,
  });

  /// Nilai string yang disimpan ke SQLite.
  final String storageValue;

  /// Label tampilan dalam Bahasa Indonesia.
  final String label;

  /// Mengonversi nilai string dari database menjadi [TaskCategory].
  static TaskCategory fromString(String? value) {
    return TaskCategory.values.firstWhere(
      (TaskCategory item) => item.storageValue == value,
      orElse: () => TaskCategory.individu,
    );
  }
}

/// Model data tugas kuliah, tenggat waktu, dan tingkat prioritas.
class TaskModel {
  /// Membuat instance [TaskModel].
  const TaskModel({
    this.id,
    this.courseId,
    required this.title,
    this.description = '',
    required this.category,
    required this.deadline,
    required this.priority,
    this.isCompleted = false,
    this.completedAt,
    required this.createdAt,
  });

  /// Primary key dari database SQLite (`null` sebelum disimpan).
  final int? id;

  /// Foreign key ke tabel `courses` (`null` jika tugas umum atau mata kuliah dihapus).
  final int? courseId;

  /// Judul tugas.
  final String title;

  /// Deskripsi atau catatan singkat tugas.
  final String description;

  /// Kategori tugas akademik.
  final TaskCategory category;

  /// Tanggal dan jam tenggat waktu pengumpulan.
  final DateTime deadline;

  /// Tingkat prioritas tugas.
  final TaskPriority priority;

  /// Status penyelesaian tugas.
  final bool isCompleted;

  /// Waktu saat tugas ditandai selesai (`null` jika belum selesai).
  final DateTime? completedAt;

  /// Waktu pembuatan data.
  final DateTime createdAt;

  /// Menandakan apakah tugas telah melewati tenggat waktu pada [reference].
  bool isOverdueAt(DateTime reference) =>
      !isCompleted && deadline.isBefore(reference);

  /// Sisa durasi menuju tenggat waktu dari [reference].
  Duration remainingFrom(DateTime reference) => deadline.difference(reference);

  /// Mengonversi objek [TaskModel] ke `Map` untuk penyimpanan SQLite.
  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      if (id != null) 'id': id,
      'course_id': courseId,
      'title': title,
      'description': description,
      'category': category.storageValue,
      'deadline': deadline.millisecondsSinceEpoch,
      'priority': priority.storageValue,
      'is_completed': isCompleted ? 1 : 0,
      'completed_at': completedAt?.millisecondsSinceEpoch,
      'created_at': createdAt.millisecondsSinceEpoch,
    };
  }

  /// Membuat instance [TaskModel] dari baris hasil query SQLite.
  factory TaskModel.fromMap(Map<String, dynamic> map) {
    final int? completedAtMs = map['completed_at'] as int?;
    return TaskModel(
      id: map['id'] as int?,
      courseId: map['course_id'] as int?,
      title: (map['title'] as String?) ?? '',
      description: (map['description'] as String?) ?? '',
      category: TaskCategory.fromString(map['category'] as String?),
      deadline: DateTime.fromMillisecondsSinceEpoch(
        (map['deadline'] as int?) ?? DateTime.now().millisecondsSinceEpoch,
      ),
      priority: TaskPriority.fromString(map['priority'] as String?),
      isCompleted: ((map['is_completed'] as int?) ?? 0) == 1,
      completedAt: completedAtMs != null
          ? DateTime.fromMillisecondsSinceEpoch(completedAtMs)
          : null,
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (map['created_at'] as int?) ?? DateTime.now().millisecondsSinceEpoch,
      ),
    );
  }

  /// Mengembalikan salinan [TaskModel] dengan beberapa properti yang diperbarui.
  ///
  /// Gunakan [clearCourseId] atau [clearCompletedAt] untuk mengatur kolom nullable
  /// kembali menjadi `null`.
  TaskModel copyWith({
    int? id,
    int? courseId,
    bool clearCourseId = false,
    String? title,
    String? description,
    TaskCategory? category,
    DateTime? deadline,
    TaskPriority? priority,
    bool? isCompleted,
    DateTime? completedAt,
    bool clearCompletedAt = false,
    DateTime? createdAt,
  }) {
    return TaskModel(
      id: id ?? this.id,
      courseId: clearCourseId ? null : (courseId ?? this.courseId),
      title: title ?? this.title,
      description: description ?? this.description,
      category: category ?? this.category,
      deadline: deadline ?? this.deadline,
      priority: priority ?? this.priority,
      isCompleted: isCompleted ?? this.isCompleted,
      completedAt: clearCompletedAt
          ? null
          : (completedAt ?? this.completedAt),
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is TaskModel &&
        other.id == id &&
        other.courseId == courseId &&
        other.title == title &&
        other.description == description &&
        other.category == category &&
        other.deadline == deadline &&
        other.priority == priority &&
        other.isCompleted == isCompleted &&
        other.completedAt == completedAt &&
        other.createdAt == createdAt;
  }

  @override
  int get hashCode => Object.hash(
    id,
    courseId,
    title,
    description,
    category,
    deadline,
    priority,
    isCompleted,
    completedAt,
    createdAt,
  );
}
