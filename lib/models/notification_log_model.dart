/// Jenis entitas sumber yang memicu pembuatan notifikasi lokal.
enum NotificationRefType {
  task(storageValue: 'task', label: 'Tugas'),
  course(storageValue: 'course', label: 'Jadwal Kuliah'),
  test(storageValue: 'test', label: 'Uji Notifikasi');

  const NotificationRefType({
    required this.storageValue,
    required this.label,
  });

  /// Nilai string yang disimpan ke SQLite.
  final String storageValue;

  /// Label tampilan dalam Bahasa Indonesia.
  final String label;

  /// Mengonversi nilai string dari database menjadi [NotificationRefType].
  static NotificationRefType fromString(String? value) {
    return NotificationRefType.values.firstWhere(
      (NotificationRefType item) => item.storageValue == value,
      orElse: () => NotificationRefType.task,
    );
  }
}

/// Status siklus hidup entri riwayat notifikasi lokal.
enum NotificationLogStatus {
  scheduled(storageValue: 'scheduled', label: 'Terjadwal'),
  sent(storageValue: 'sent', label: 'Terkirim'),
  cancelled(storageValue: 'cancelled', label: 'Dibatalkan');

  const NotificationLogStatus({
    required this.storageValue,
    required this.label,
  });

  /// Nilai string yang disimpan ke SQLite.
  final String storageValue;

  /// Label status dalam Bahasa Indonesia.
  final String label;

  /// Mengonversi nilai string dari database menjadi [NotificationLogStatus].
  static NotificationLogStatus fromString(String? value) {
    return NotificationLogStatus.values.firstWhere(
      (NotificationLogStatus item) => item.storageValue == value,
      orElse: () => NotificationLogStatus.scheduled,
    );
  }
}

/// Model data riwayat penjadwalan dan pengiriman notifikasi lokal.
class NotificationLogModel {
  /// Membuat instance [NotificationLogModel].
  const NotificationLogModel({
    this.id,
    required this.notificationId,
    required this.refType,
    this.refId,
    required this.title,
    required this.body,
    required this.scheduledAt,
    required this.status,
    required this.createdAt,
  });

  /// Primary key dari database SQLite (`null` sebelum disimpan).
  final int? id;

  /// ID numerik notifikasi yang didaftarkan ke OS.
  final int notificationId;

  /// Jenis sumber notifikasi (tugas, jadwal kuliah, atau uji notifikasi).
  final NotificationRefType refType;

  /// ID entitas sumber (`courses.id` atau `tasks.id`).
  final int? refId;

  /// Judul notifikasi.
  final String title;

  /// Isi pesan notifikasi.
  final String body;

  /// Waktu eksekusi atau jadwal pemicu notifikasi.
  final DateTime scheduledAt;

  /// Status notifikasi saat ini.
  final NotificationLogStatus status;

  /// Waktu pencatatan log ke database.
  final DateTime createdAt;

  /// Mengonversi objek [NotificationLogModel] ke `Map` untuk penyimpanan SQLite.
  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      if (id != null) 'id': id,
      'notification_id': notificationId,
      'ref_type': refType.storageValue,
      'ref_id': refId,
      'title': title,
      'body': body,
      'scheduled_at': scheduledAt.millisecondsSinceEpoch,
      'status': status.storageValue,
      'created_at': createdAt.millisecondsSinceEpoch,
    };
  }

  /// Membuat instance [NotificationLogModel] dari baris hasil query SQLite.
  factory NotificationLogModel.fromMap(Map<String, dynamic> map) {
    return NotificationLogModel(
      id: map['id'] as int?,
      notificationId: (map['notification_id'] as int?) ?? 0,
      refType: NotificationRefType.fromString(map['ref_type'] as String?),
      refId: map['ref_id'] as int?,
      title: (map['title'] as String?) ?? '',
      body: (map['body'] as String?) ?? '',
      scheduledAt: DateTime.fromMillisecondsSinceEpoch(
        (map['scheduled_at'] as int?) ?? DateTime.now().millisecondsSinceEpoch,
      ),
      status: NotificationLogStatus.fromString(map['status'] as String?),
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (map['created_at'] as int?) ?? DateTime.now().millisecondsSinceEpoch,
      ),
    );
  }

  /// Mengembalikan salinan [NotificationLogModel] dengan beberapa properti yang diperbarui.
  NotificationLogModel copyWith({
    int? id,
    int? notificationId,
    NotificationRefType? refType,
    int? refId,
    String? title,
    String? body,
    DateTime? scheduledAt,
    NotificationLogStatus? status,
    DateTime? createdAt,
  }) {
    return NotificationLogModel(
      id: id ?? this.id,
      notificationId: notificationId ?? this.notificationId,
      refType: refType ?? this.refType,
      refId: refId ?? this.refId,
      title: title ?? this.title,
      body: body ?? this.body,
      scheduledAt: scheduledAt ?? this.scheduledAt,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is NotificationLogModel &&
        other.id == id &&
        other.notificationId == notificationId &&
        other.refType == refType &&
        other.refId == refId &&
        other.title == title &&
        other.body == body &&
        other.scheduledAt == scheduledAt &&
        other.status == status &&
        other.createdAt == createdAt;
  }

  @override
  int get hashCode => Object.hash(
    id,
    notificationId,
    refType,
    refId,
    title,
    body,
    scheduledAt,
    status,
    createdAt,
  );
}
