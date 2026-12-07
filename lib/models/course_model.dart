/// Model data untuk jadwal mata kuliah pada aplikasi TugasTrack.
class CourseModel {
  /// Membuat instance [CourseModel].
  const CourseModel({
    this.id,
    required this.name,
    required this.classCode,
    required this.lecturer,
    required this.room,
    required this.dayOfWeek,
    required this.startMinutes,
    required this.endMinutes,
    required this.colorValue,
    this.reminderEnabled = true,
    this.reminderMinutesBefore = 15,
    required this.createdAt,
  });

  /// Primary key dari database SQLite (`null` sebelum disimpan).
  final int? id;

  /// Nama mata kuliah, misalnya "Pemrograman Mobile".
  final String name;

  /// Kode mata kuliah atau kelas, misalnya "IF-302 / A".
  final String classCode;

  /// Nama dosen pengampu.
  final String lecturer;

  /// Ruang kuliah atau gedung.
  final String room;

  /// Hari kuliah mengikuti standar ISO (`1` = Senin hingga `6` = Sabtu).
  final int dayOfWeek;

  /// Waktu mulai dalam menit sejak pukul 00:00 (contoh: 08:30 = 510).
  final int startMinutes;

  /// Waktu selesai dalam menit sejak pukul 00:00 (contoh: 10:10 = 610).
  final int endMinutes;

  /// Nilai ARGB warna identitas kartu mata kuliah.
  final int colorValue;

  /// Menandakan apakah pengingat otomatis sebelum kelas diaktifkan.
  final bool reminderEnabled;

  /// Jeda menit pengingat sebelum kelas dimulai (misalnya 15 atau 30 menit).
  final int reminderMinutesBefore;

  /// Waktu pembuatan data.
  final DateTime createdAt;

  /// Jam mulai (0-23).
  int get startHour => startMinutes ~/ 60;

  /// Menit mulai (0-59).
  int get startMinute => startMinutes % 60;

  /// Jam selesai (0-23).
  int get endHour => endMinutes ~/ 60;

  /// Menit selesai (0-59).
  int get endMinute => endMinutes % 60;

  /// Durasi perkuliahan dalam menit.
  int get durationMinutes =>
      endMinutes > startMinutes ? endMinutes - startMinutes : 0;

  /// Format jam mulai `HH:mm`.
  String get startTimeFormatted => _formatMinutes(startMinutes);

  /// Format jam selesai `HH:mm`.
  String get endTimeFormatted => _formatMinutes(endMinutes);

  /// Format rentang waktu `HH:mm - HH:mm`.
  String get timeRangeFormatted => '$startTimeFormatted - $endTimeFormatted';

  /// Mengonversi objek [CourseModel] ke `Map` untuk penyimpanan SQLite.
  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      if (id != null) 'id': id,
      'name': name,
      'class_code': classCode,
      'lecturer': lecturer,
      'room': room,
      'day_of_week': dayOfWeek,
      'start_minutes': startMinutes,
      'end_minutes': endMinutes,
      'color_value': colorValue,
      'reminder_enabled': reminderEnabled ? 1 : 0,
      'reminder_minutes_before': reminderMinutesBefore,
      'created_at': createdAt.millisecondsSinceEpoch,
    };
  }

  /// Membuat instance [CourseModel] dari baris hasil query SQLite.
  factory CourseModel.fromMap(Map<String, dynamic> map) {
    return CourseModel(
      id: map['id'] as int?,
      name: (map['name'] as String?) ?? '',
      classCode: (map['class_code'] as String?) ?? '',
      lecturer: (map['lecturer'] as String?) ?? '',
      room: (map['room'] as String?) ?? '',
      dayOfWeek: (map['day_of_week'] as int?) ?? DateTime.monday,
      startMinutes: (map['start_minutes'] as int?) ?? 480,
      endMinutes: (map['end_minutes'] as int?) ?? 580,
      colorValue: (map['color_value'] as int?) ?? 0xFF2563EB,
      reminderEnabled: ((map['reminder_enabled'] as int?) ?? 1) == 1,
      reminderMinutesBefore: (map['reminder_minutes_before'] as int?) ?? 15,
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (map['created_at'] as int?) ?? DateTime.now().millisecondsSinceEpoch,
      ),
    );
  }

  /// Mengembalikan salinan [CourseModel] dengan beberapa properti yang diperbarui.
  CourseModel copyWith({
    int? id,
    String? name,
    String? classCode,
    String? lecturer,
    String? room,
    int? dayOfWeek,
    int? startMinutes,
    int? endMinutes,
    int? colorValue,
    bool? reminderEnabled,
    int? reminderMinutesBefore,
    DateTime? createdAt,
  }) {
    return CourseModel(
      id: id ?? this.id,
      name: name ?? this.name,
      classCode: classCode ?? this.classCode,
      lecturer: lecturer ?? this.lecturer,
      room: room ?? this.room,
      dayOfWeek: dayOfWeek ?? this.dayOfWeek,
      startMinutes: startMinutes ?? this.startMinutes,
      endMinutes: endMinutes ?? this.endMinutes,
      colorValue: colorValue ?? this.colorValue,
      reminderEnabled: reminderEnabled ?? this.reminderEnabled,
      reminderMinutesBefore:
          reminderMinutesBefore ?? this.reminderMinutesBefore,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  /// Mengecek apakah kelas sedang berlangsung pada waktu [reference].
  bool isOngoingAt(DateTime reference) {
    if (reference.weekday != dayOfWeek) {
      return false;
    }
    final int currentMinutes = reference.hour * 60 + reference.minute;
    return currentMinutes >= startMinutes && currentMinutes < endMinutes;
  }

  /// Mengecek apakah kelas dijadwalkan hari ini dan belum dimulai pada [reference].
  bool isUpcomingTodayAt(DateTime reference) {
    if (reference.weekday != dayOfWeek) {
      return false;
    }
    final int currentMinutes = reference.hour * 60 + reference.minute;
    return currentMinutes < startMinutes;
  }

  /// Menghitung sisa menit sebelum kelas dimulai jika berlangsung hari ini.
  int minutesUntilStartOnSameDay(DateTime reference) {
    final int currentMinutes = reference.hour * 60 + reference.minute;
    return startMinutes - currentMinutes;
  }

  static String _formatMinutes(int totalMinutes) {
    final int clamped = totalMinutes.clamp(0, 1439);
    final String hours = (clamped ~/ 60).toString().padLeft(2, '0');
    final String minutes = (clamped % 60).toString().padLeft(2, '0');
    return '$hours:$minutes';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is CourseModel &&
        other.id == id &&
        other.name == name &&
        other.classCode == classCode &&
        other.lecturer == lecturer &&
        other.room == room &&
        other.dayOfWeek == dayOfWeek &&
        other.startMinutes == startMinutes &&
        other.endMinutes == endMinutes &&
        other.colorValue == colorValue &&
        other.reminderEnabled == reminderEnabled &&
        other.reminderMinutesBefore == reminderMinutesBefore &&
        other.createdAt == createdAt;
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    classCode,
    lecturer,
    room,
    dayOfWeek,
    startMinutes,
    endMinutes,
    colorValue,
    reminderEnabled,
    reminderMinutesBefore,
    createdAt,
  );
}
