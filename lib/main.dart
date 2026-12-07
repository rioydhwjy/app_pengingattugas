import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'core/theme/app_theme.dart';
import 'core/utils/date_helper.dart';
import 'providers/course_provider.dart';
import 'providers/settings_provider.dart';
import 'providers/task_provider.dart';
import 'screens/main_navigation_screen.dart';
import 'services/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await DateHelper.ensureInitialized();
  await NotificationService.instance.init();

  runApp(const TugasTrackApp());
}

/// Root widget aplikasi TugasTrack dengan konfigurasi MultiProvider,
/// Material Design 3, dan lokalisasi Bahasa Indonesia.
class TugasTrackApp extends StatelessWidget {
  /// Membuat instance [TugasTrackApp].
  ///
  /// Parameter opsional mempermudah injeksi provider pada pengujian widget.
  const TugasTrackApp({
    super.key,
    this.courseProvider,
    this.taskProvider,
    this.settingsProvider,
    this.autoLoadData = true,
  });

  /// Provider opsional untuk domain jadwal kuliah.
  final CourseProvider? courseProvider;

  /// Provider opsional untuk domain daftar tugas.
  final TaskProvider? taskProvider;

  /// Provider opsional untuk domain pengaturan dan notifikasi.
  final SettingsProvider? settingsProvider;

  /// Menentukan apakah provider otomatis memuat data SQLite saat inisialisasi.
  final bool autoLoadData;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: <ChangeNotifierProvider<ChangeNotifier>>[
        ChangeNotifierProvider<CourseProvider>(
          create: (_) {
            final CourseProvider provider = courseProvider ?? CourseProvider();
            if (autoLoadData) {
              provider.loadCourses();
            }
            return provider;
          },
        ),
        ChangeNotifierProvider<TaskProvider>(
          create: (_) {
            final TaskProvider provider = taskProvider ?? TaskProvider();
            if (autoLoadData) {
              provider.loadTasks();
            }
            return provider;
          },
        ),
        ChangeNotifierProvider<SettingsProvider>(
          create: (_) {
            final SettingsProvider provider =
                settingsProvider ?? SettingsProvider();
            if (autoLoadData) {
              provider.loadSettings();
            }
            return provider;
          },
        ),
      ],
      child: Consumer<SettingsProvider>(
        builder: (
          BuildContext context,
          SettingsProvider settings,
          Widget? child,
        ) {
          return MaterialApp(
            title: 'TugasTrack',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: settings.themeMode,
            locale: const Locale('id', 'ID'),
            supportedLocales: const <Locale>[
              Locale('id', 'ID'),
              Locale('en', 'US'),
            ],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: const MainNavigationScreen(),
          );
        },
      ),
    );
  }
}
