import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/course_provider.dart';
import '../providers/task_provider.dart';
import '../services/notification_service.dart';
import 'course_form_screen.dart';
import 'home_screen.dart';
import 'schedule_screen.dart';
import 'settings_screen.dart';
import 'task_form_screen.dart';
import 'tasks_screen.dart';

/// Shell navigasi utama TugasTrack dengan Bottom Navigation Bar
/// (Beranda, Jadwal Kuliah, Daftar Tugas, dan Pengaturan).
class MainNavigationScreen extends StatefulWidget {
  /// Membuat instance [MainNavigationScreen].
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  int _currentIndex = 0;
  StreamSubscription<String?>? _tapSubscription;

  @override
  void initState() {
    super.initState();
    _tapSubscription = NotificationService.instance.onNotificationTap.listen((
      String? payload,
    ) {
      if (!mounted || payload == null) return;
      if (payload.startsWith('task:')) {
        setState(() => _currentIndex = 2);
      } else if (payload.startsWith('course:')) {
        setState(() => _currentIndex = 1);
      }
    });
  }

  @override
  void dispose() {
    _tapSubscription?.cancel();
    super.dispose();
  }

  void _navigateToTab(int index) {
    setState(() => _currentIndex = index);
  }

  Future<void> _showQuickAddSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (BuildContext sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Tambah Data Baru',
                  style: Theme.of(sheetContext).textTheme.titleMedium,
                ),
                const SizedBox(height: 10),
                ListTile(
                  leading: const CircleAvatar(
                    child: Icon(Icons.assignment_add),
                  ),
                  title: const Text('Tambah Tugas & Tenggat'),
                  subtitle: const Text(
                    'Catat tugas baru dengan prioritas & pengingat otomatis',
                  ),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    Navigator.of(context).push(
                      MaterialPageRoute<bool>(
                        builder: (_) => const TaskFormScreen(),
                      ),
                    );
                  },
                ),
                ListTile(
                  leading: const CircleAvatar(
                    child: Icon(Icons.calendar_month_outlined),
                  ),
                  title: const Text('Tambah Jadwal Kuliah'),
                  subtitle: const Text(
                    'Simpan mata kuliah mingguan dan pengingat sebelum masuk',
                  ),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    Navigator.of(context).push(
                      MaterialPageRoute<bool>(
                        builder: (_) => const CourseFormScreen(),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget? _buildFloatingActionButton(BuildContext context) {
    switch (_currentIndex) {
      case 0:
        return FloatingActionButton.extended(
          onPressed: _showQuickAddSheet,
          icon: const Icon(Icons.add_rounded),
          label: const Text('Tambah'),
        );
      case 1:
        return FloatingActionButton.extended(
          onPressed: () {
            final int activeDay = context.read<CourseProvider>().selectedDay;
            Navigator.of(context).push(
              MaterialPageRoute<bool>(
                builder: (_) => CourseFormScreen(initialDay: activeDay),
              ),
            );
          },
          icon: const Icon(Icons.add_rounded),
          label: const Text('Jadwal'),
        );
      case 2:
        return FloatingActionButton.extended(
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute<bool>(
                builder: (_) => const TaskFormScreen(),
              ),
            );
          },
          icon: const Icon(Icons.add_rounded),
          label: const Text('Tugas'),
        );
      default:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final int pendingTaskCount = context.select<TaskProvider, int>(
      (TaskProvider p) => p.pendingCount,
    );

    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: <Widget>[
          HomeScreen(onNavigateToTab: _navigateToTab),
          const ScheduleScreen(),
          const TasksScreen(),
          const SettingsScreen(),
        ],
      ),
      floatingActionButton: _buildFloatingActionButton(context),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: _navigateToTab,
        destinations: <NavigationDestination>[
          const NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Beranda',
          ),
          const NavigationDestination(
            icon: Icon(Icons.calendar_today_outlined),
            selectedIcon: Icon(Icons.calendar_today_rounded),
            label: 'Jadwal',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: pendingTaskCount > 0,
              label: Text('$pendingTaskCount'),
              child: const Icon(Icons.task_alt_outlined),
            ),
            selectedIcon: Badge(
              isLabelVisible: pendingTaskCount > 0,
              label: Text('$pendingTaskCount'),
              child: const Icon(Icons.task_alt_rounded),
            ),
            label: 'Tugas',
          ),
          const NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings_rounded),
            label: 'Pengaturan',
          ),
        ],
      ),
    );
  }
}
