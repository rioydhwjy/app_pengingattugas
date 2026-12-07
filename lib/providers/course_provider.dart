import 'package:flutter/foundation.dart';

import '../models/course_model.dart';
import '../services/database_service.dart';
import '../services/notification_service.dart';

/// Ringkasan status perkuliahan hari ini untuk kartu sorotan di Beranda.
class CourseDashboardStatus {
  /// Membuat instance [CourseDashboardStatus].
  const CourseDashboardStatus({
    this.ongoingCourse,
    this.nextCourse,
    required this.todayCourses,
    required this.finishedTodayCount,
  });

  /// Mata kuliah yang sedang berlangsung saat ini (`null` jika tidak ada).
  final CourseModel? ongoingCourse;

  /// Mata kuliah berikutnya hari ini yang belum dimulai (`null` jika selesai semua).
  final CourseModel? nextCourse;

  /// Seluruh jadwal kuliah pada hari ini.
  final List<CourseModel> todayCourses;

  /// Jumlah kelas hari ini yang jam selesainya telah berlalu.
  final int finishedTodayCount;
}

/// State management domain jadwal kuliah berbasis [ChangeNotifier].
class CourseProvider extends ChangeNotifier {
  /// Membuat instance [CourseProvider] dengan dependency yang dapat diinjeksi.
  CourseProvider({
    DatabaseService? databaseService,
    NotificationService? notificationService,
  }) : _db = databaseService ?? DatabaseService.instance,
       _notifications = notificationService ?? NotificationService.instance,
       _selectedDay = DateTime.now().weekday > DateTime.saturday
           ? DateTime.monday
           : DateTime.now().weekday;

  final DatabaseService _db;
  final NotificationService _notifications;

  List<CourseModel> _courses = <CourseModel>[];
  int _selectedDay;
  bool _isLoading = false;
  String? _errorMessage;

  /// Seluruh daftar mata kuliah yang tersimpan (tidak dapat dimodifikasi langsung).
  List<CourseModel> get courses => List<CourseModel>.unmodifiable(_courses);

  /// Hari terpilih (`1` = Senin s.d. `6` = Sabtu) pada tab Jadwal Kuliah.
  int get selectedDay => _selectedDay;

  /// Status proses pemuatan data dari SQLite.
  bool get isLoading => _isLoading;

  /// Pesan kesalahan terakhir jika operasi gagal.
  String? get errorMessage => _errorMessage;

  /// Peta ID mata kuliah ke objek [CourseModel] untuk lookup cepat O(1).
  Map<int, CourseModel> get courseMap => <int, CourseModel>{
    for (final CourseModel course in _courses)
      if (course.id != null) course.id!: course,
  };

  /// Mengembalikan daftar jadwal kuliah untuk [dayOfWeek] terurut jam mulai.
  List<CourseModel> coursesForDay(int dayOfWeek) {
    final List<CourseModel> result = _courses
        .where((CourseModel c) => c.dayOfWeek == dayOfWeek)
        .toList();
    result.sort((CourseModel a, CourseModel b) {
      return a.startMinutes.compareTo(b.startMinutes);
    });
    return result;
  }

  /// Daftar jadwal kuliah untuk hari yang sedang dipilih di tab.
  List<CourseModel> get selectedDayCourses => coursesForDay(_selectedDay);

  /// Daftar jadwal kuliah untuk hari ini.
  List<CourseModel> get todayCourses => coursesForDay(DateTime.now().weekday);

  /// Mencari mata kuliah berdasarkan [id].
  CourseModel? getCourseById(int? id) {
    if (id == null) {
      return null;
    }
    return courseMap[id];
  }

  /// Menghitung status kelas yang sedang berlangsung & berikutnya pada [now].
  CourseDashboardStatus getTodayHighlight(DateTime now) {
    final List<CourseModel> today = coursesForDay(now.weekday);
    final int currentMinutes = now.hour * 60 + now.minute;

    CourseModel? ongoing;
    CourseModel? next;
    int finished = 0;

    for (final CourseModel course in today) {
      if (course.isOngoingAt(now)) {
        ongoing ??= course;
      } else if (course.isUpcomingTodayAt(now)) {
        next ??= course;
      } else if (currentMinutes >= course.endMinutes) {
        finished++;
      }
    }

    return CourseDashboardStatus(
      ongoingCourse: ongoing,
      nextCourse: next,
      todayCourses: today,
      finishedTodayCount: finished,
    );
  }

  /// Mengubah tab hari aktif (`1` = Senin .. `6` = Sabtu).
  void selectDay(int dayOfWeek) {
    final int clamped = dayOfWeek.clamp(DateTime.monday, DateTime.saturday);
    if (_selectedDay == clamped) {
      return;
    }
    _selectedDay = clamped;
    notifyListeners();
  }

  /// Memuat seluruh jadwal kuliah dari database SQLite.
  Future<void> loadCourses() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _courses = await _db.getAllCourses();
      _sortCoursesInMemory();
    } catch (error) {
      _errorMessage = 'Gagal memuat jadwal kuliah: $error';
      debugPrint(_errorMessage);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Menambahkan mata kuliah baru sekaligus menjadwalkan pengingat kelasnya.
  Future<CourseModel> addCourse(CourseModel course) async {
    _errorMessage = null;
    final int id = await _db.insertCourse(course);
    final CourseModel savedCourse = course.copyWith(id: id);
    _courses = <CourseModel>[..._courses, savedCourse];
    _sortCoursesInMemory();
    _selectedDay = savedCourse.dayOfWeek;
    notifyListeners();

    await _notifications.scheduleCourseReminder(savedCourse);
    return savedCourse;
  }

  /// Memperbarui jadwal mata kuliah dan menjadwalkan ulang notifikasinya.
  Future<void> updateCourse(CourseModel course) async {
    _errorMessage = null;
    await _db.updateCourse(course);
    _courses = _courses
        .map((CourseModel item) => item.id == course.id ? course : item)
        .toList();
    _sortCoursesInMemory();
    _selectedDay = course.dayOfWeek;
    notifyListeners();

    await _notifications.scheduleCourseReminder(course);
  }

  /// Mengaktifkan atau menonaktifkan pengingat sebelum kelas dimulai.
  Future<void> toggleCourseReminder(CourseModel course, bool enabled) async {
    final CourseModel updated = course.copyWith(reminderEnabled: enabled);
    await updateCourse(updated);
  }

  /// Menghapus mata kuliah dan membatalkan notifikasi mingguan terkait.
  Future<void> deleteCourse(int courseId) async {
    _errorMessage = null;
    await _notifications.cancelCourseReminder(courseId);
    await _db.deleteCourse(courseId);
    _courses = _courses
        .where((CourseModel item) => item.id != courseId)
        .toList();
    notifyListeners();
  }

  void _sortCoursesInMemory() {
    _courses.sort((CourseModel a, CourseModel b) {
      final int dayCompare = a.dayOfWeek.compareTo(b.dayOfWeek);
      if (dayCompare != 0) {
        return dayCompare;
      }
      return a.startMinutes.compareTo(b.startMinutes);
    });
  }
}
