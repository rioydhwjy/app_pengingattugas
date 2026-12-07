import 'package:flutter/foundation.dart';

import '../core/utils/date_helper.dart';
import '../core/utils/priority_calculator.dart';
import '../models/task_model.dart';
import '../services/database_service.dart';
import '../services/notification_service.dart';

/// Filter status penyelesaian tugas.
enum TaskFilterStatus {
  pending('Belum Selesai'),
  completed('Selesai'),
  all('Semua');

  const TaskFilterStatus(this.label);

  final String label;
}

/// Ringkasan progres penyelesaian tugas harian atau mingguan.
class TaskProgressSummary {
  /// Membuat instance [TaskProgressSummary].
  const TaskProgressSummary({
    required this.completedCount,
    required this.totalCount,
  });

  /// Jumlah tugas yang selesai dalam periode terkait.
  final int completedCount;

  /// Total tugas dalam periode terkait.
  final int totalCount;

  /// Rasio progres antara `0.0` hingga `1.0`.
  double get progressRatio =>
      totalCount == 0 ? 0.0 : (completedCount / totalCount).clamp(0.0, 1.0);

  /// Persentase progres dalam bilangan bulat `0..100`.
  int get percentage => (progressRatio * 100).round();
}

/// State management domain tugas, prioritas, filter, dan pengingat bertingkat.
class TaskProvider extends ChangeNotifier {
  /// Membuat instance [TaskProvider] dengan dependency yang dapat diinjeksi.
  TaskProvider({
    DatabaseService? databaseService,
    NotificationService? notificationService,
  }) : _db = databaseService ?? DatabaseService.instance,
       _notifications = notificationService ?? NotificationService.instance;

  final DatabaseService _db;
  final NotificationService _notifications;

  List<TaskModel> _tasks = <TaskModel>[];
  TaskFilterStatus _statusFilter = TaskFilterStatus.pending;
  TaskPriority? _priorityFilter;
  int? _courseFilterId;
  String _searchQuery = '';
  TaskSortMode _sortMode = TaskSortMode.combinedUrgency;
  bool _isLoading = false;
  String? _errorMessage;

  /// Seluruh daftar tugas dari SQLite.
  List<TaskModel> get allTasks => List<TaskModel>.unmodifiable(_tasks);

  /// Filter status saat ini.
  TaskFilterStatus get statusFilter => _statusFilter;

  /// Filter tingkat prioritas (`null` berarti semua prioritas).
  TaskPriority? get priorityFilter => _priorityFilter;

  /// Filter mata kuliah (`null` berarti semua mata kuliah).
  int? get courseFilterId => _courseFilterId;

  /// Kata kunci pencarian tugas.
  String get searchQuery => _searchQuery;

  /// Mode penyortiran tugas aktif.
  TaskSortMode get sortMode => _sortMode;

  /// Status proses pemuatan data dari SQLite.
  bool get isLoading => _isLoading;

  /// Pesan kesalahan terakhir jika operasi gagal.
  String? get errorMessage => _errorMessage;

  /// Jumlah tugas yang belum selesai.
  int get pendingCount => _tasks.where((TaskModel t) => !t.isCompleted).length;

  /// Jumlah tugas yang sudah selesai.
  int get completedCount => _tasks.where((TaskModel t) => t.isCompleted).length;

  /// Jumlah tugas aktif yang melewati tenggat waktu.
  int get overdueCount {
    final DateTime now = DateTime.now();
    return _tasks.where((TaskModel t) => t.isOverdueAt(now)).length;
  }

  /// Jumlah tugas aktif dengan prioritas Tinggi / Urgent.
  int get urgentPriorityPendingCount => _tasks
      .where(
        (TaskModel t) =>
            !t.isCompleted && t.priority == TaskPriority.tinggi,
      )
      .length;

  /// Daftar tugas belum selesai yang disortir berdasarkan kombinasi prioritas
  /// tertinggi dan tenggat terdekat untuk Dashboard Beranda.
  List<TaskModel> get urgentPendingTasks {
    final DateTime now = DateTime.now();
    final List<TaskModel> pending = _tasks
        .where((TaskModel t) => !t.isCompleted)
        .toList();
    pending.sort(
      (TaskModel a, TaskModel b) => PriorityCalculator.compareTasks(
        a,
        b,
        mode: TaskSortMode.combinedUrgency,
        now: now,
      ),
    );
    return pending;
  }

  /// Daftar tugas sesuai filter status, prioritas, mata kuliah, pencarian,
  /// dan mode penyortiran yang dipilih.
  List<TaskModel> get filteredTasks {
    final DateTime now = DateTime.now();
    final String normalizedQuery = _searchQuery.trim().toLowerCase();

    final List<TaskModel> result = _tasks.where((TaskModel task) {
      switch (_statusFilter) {
        case TaskFilterStatus.pending:
          if (task.isCompleted) return false;
        case TaskFilterStatus.completed:
          if (!task.isCompleted) return false;
        case TaskFilterStatus.all:
          break;
      }

      if (_priorityFilter != null && task.priority != _priorityFilter) {
        return false;
      }

      if (_courseFilterId != null && task.courseId != _courseFilterId) {
        return false;
      }

      if (normalizedQuery.isNotEmpty) {
        final bool matchTitle = task.title.toLowerCase().contains(
          normalizedQuery,
        );
        final bool matchDesc = task.description.toLowerCase().contains(
          normalizedQuery,
        );
        final bool matchCat = task.category.label.toLowerCase().contains(
          normalizedQuery,
        );
        if (!matchTitle && !matchDesc && !matchCat) {
          return false;
        }
      }

      return true;
    }).toList();

    result.sort(
      (TaskModel a, TaskModel b) => PriorityCalculator.compareTasks(
        a,
        b,
        mode: _sortMode,
        now: now,
      ),
    );
    return result;
  }

  /// Mengembalikan jumlah tugas aktif yang terhubung ke mata kuliah [courseId].
  int pendingCountForCourse(int courseId) {
    return _tasks
        .where((TaskModel t) => !t.isCompleted && t.courseId == courseId)
        .length;
  }

  /// Menghitung progres penyelesaian tugas harian untuk tanggal [now].
  TaskProgressSummary getDailyProgress(DateTime now) {
    final List<TaskModel> dailyTasks = _tasks.where((TaskModel task) {
      final bool dueToday = DateHelper.isSameDay(task.deadline, now);
      final bool completedToday =
          task.isCompleted &&
          task.completedAt != null &&
          DateHelper.isSameDay(task.completedAt!, now);
      return dueToday || completedToday;
    }).toList();

    final int completed = dailyTasks
        .where((TaskModel t) => t.isCompleted)
        .length;
    return TaskProgressSummary(
      completedCount: completed,
      totalCount: dailyTasks.length,
    );
  }

  /// Menghitung progres penyelesaian tugas mingguan (Senin-Minggu) untuk [now].
  TaskProgressSummary getWeeklyProgress(DateTime now) {
    final DateTime weekStart = DateHelper.startOfWeekMonday(now);
    final DateTime weekEnd = DateHelper.endOfWeekSunday(now);

    bool inCurrentWeek(DateTime dt) =>
        !dt.isBefore(weekStart) && !dt.isAfter(weekEnd);

    final List<TaskModel> weeklyTasks = _tasks.where((TaskModel task) {
      final bool dueThisWeek = inCurrentWeek(task.deadline);
      final bool completedThisWeek =
          task.isCompleted &&
          task.completedAt != null &&
          inCurrentWeek(task.completedAt!);
      return dueThisWeek || completedThisWeek;
    }).toList();

    final int completed = weeklyTasks
        .where((TaskModel t) => t.isCompleted)
        .length;
    return TaskProgressSummary(
      completedCount: completed,
      totalCount: weeklyTasks.length,
    );
  }

  /// Memuat seluruh daftar tugas dari SQLite.
  Future<void> loadTasks() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _tasks = await _db.getAllTasks();
    } catch (error) {
      _errorMessage = 'Gagal memuat daftar tugas: $error';
      debugPrint(_errorMessage);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Mengubah filter status (Belum Selesai / Selesai / Semua).
  void setStatusFilter(TaskFilterStatus filter) {
    if (_statusFilter == filter) return;
    _statusFilter = filter;
    notifyListeners();
  }

  /// Mengubah filter tingkat prioritas (`null` untuk menampilkan semua).
  void setPriorityFilter(TaskPriority? priority) {
    if (_priorityFilter == priority) return;
    _priorityFilter = priority;
    notifyListeners();
  }

  /// Mengubah filter mata kuliah (`null` untuk menampilkan semua).
  void setCourseFilter(int? courseId) {
    if (_courseFilterId == courseId) return;
    _courseFilterId = courseId;
    notifyListeners();
  }

  /// Mengubah kata kunci pencarian.
  void setSearchQuery(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    notifyListeners();
  }

  /// Mengubah mode penyortiran tugas.
  void setSortMode(TaskSortMode mode) {
    if (_sortMode == mode) return;
    _sortMode = mode;
    notifyListeners();
  }

  /// Mereset filter prioritas, mata kuliah, dan pencarian ke kondisi awal.
  void clearFilters() {
    _priorityFilter = null;
    _courseFilterId = null;
    _searchQuery = '';
    notifyListeners();
  }

  /// Menambahkan tugas baru dan menjadwalkan pengingat bertingkat sesuai prioritas.
  Future<TaskModel> addTask(TaskModel task, {String? courseName}) async {
    _errorMessage = null;
    final int id = await _db.insertTask(task);
    final TaskModel savedTask = task.copyWith(id: id);
    _tasks = <TaskModel>[..._tasks, savedTask];
    notifyListeners();

    await _notifications.scheduleTaskReminders(
      savedTask,
      courseName: courseName,
    );
    return savedTask;
  }

  /// Memperbarui detail tugas dan menjadwalkan ulang pengingatnya.
  Future<void> updateTask(TaskModel task, {String? courseName}) async {
    _errorMessage = null;
    await _db.updateTask(task);
    _tasks = _tasks
        .map((TaskModel item) => item.id == task.id ? task : item)
        .toList();
    notifyListeners();

    await _notifications.scheduleTaskReminders(task, courseName: courseName);
  }

  /// Menandai tugas selesai/belum selesai dan membatalkan atau menjadwalkan
  /// ulang notifikasi secara otomatis.
  Future<void> toggleTaskCompletion(
    TaskModel task, {
    String? courseName,
  }) async {
    if (task.id == null) return;
    final bool nextCompleted = !task.isCompleted;
    final DateTime? nextCompletedAt = nextCompleted ? DateTime.now() : null;

    await _db.toggleTaskCompletion(task.id!, nextCompleted);

    final TaskModel updated = task.copyWith(
      isCompleted: nextCompleted,
      completedAt: nextCompletedAt,
      clearCompletedAt: !nextCompleted,
    );

    _tasks = _tasks
        .map((TaskModel item) => item.id == task.id ? updated : item)
        .toList();
    notifyListeners();

    if (nextCompleted) {
      await _notifications.cancelTaskReminders(task.id!);
    } else {
      await _notifications.scheduleTaskReminders(
        updated,
        courseName: courseName,
      );
    }
  }

  /// Menghapus tugas dari database dan membatalkan seluruh pengingatnya.
  Future<void> deleteTask(int taskId) async {
    _errorMessage = null;
    await _notifications.cancelTaskReminders(taskId);
    await _db.deleteTask(taskId);
    _tasks = _tasks.where((TaskModel item) => item.id != taskId).toList();
    notifyListeners();
  }

  /// Menyinkronkan state tugas di memori ketika mata kuliah terkait dihapus.
  Future<void> handleCourseDeleted(int deletedCourseId) async {
    bool changed = false;
    final List<TaskModel> affectedPendingTasks = <TaskModel>[];

    _tasks = _tasks.map((TaskModel task) {
      if (task.courseId == deletedCourseId) {
        changed = true;
        final TaskModel updated = task.copyWith(clearCourseId: true);
        if (!updated.isCompleted) {
          affectedPendingTasks.add(updated);
        }
        return updated;
      }
      return task;
    }).toList();

    if (_courseFilterId == deletedCourseId) {
      _courseFilterId = null;
      changed = true;
    }

    if (changed) {
      notifyListeners();
      for (final TaskModel task in affectedPendingTasks) {
        await _notifications.scheduleTaskReminders(task);
      }
    }
  }
}
