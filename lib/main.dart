import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/db.dart';
import 'data/repository.dart';
import 'services/notifications.dart';
import 'services/share_export.dart';
import 'ui/screens/lock_screen.dart';
import 'ui/screens/onboarding.dart';
import 'ui/screens/shell.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final db = await AppDb.open();
  final app = AppState(db, prefs);
  await app.load();
  runApp(ChangeNotifierProvider.value(value: app, child: const GymNexusApp()));
  // Background housekeeping after first frame.
  BackupService.autoBackupIfDue(app);
  rescheduleDaily(app);
}

Future<void> rescheduleDaily(AppState app) async {
  try {
    if (!app.notifyEnabled || !app.onboarded) {
      await NotificationService.instance.cancelDaily();
      return;
    }
    final s = app.dueSummary();
    await NotificationService.instance.scheduleDaily(
        hour: app.notifyHour, minute: app.notifyMinute, overdue: s.overdue, expiring: s.expiring);
  } catch (_) {}
}

class GymNexusApp extends StatelessWidget {
  const GymNexusApp({super.key});
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return MaterialApp(
      title: 'GymNexus',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: app.themeMode,
      home: const RootGate(),
    );
  }
}

/// Onboarding → (app lock) → home shell.
class RootGate extends StatefulWidget {
  const RootGate({super.key});
  @override
  State<RootGate> createState() => _RootGateState();
}

class _RootGateState extends State<RootGate> with WidgetsBindingObserver {
  bool _unlocked = false;
  DateTime? _pausedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _pausedAt = DateTime.now();
    if (state == AppLifecycleState.resumed && _pausedAt != null) {
      // Re-lock after 2 minutes in background.
      if (DateTime.now().difference(_pausedAt!).inMinutes >= 2 && mounted) {
        setState(() => _unlocked = false);
      }
      _pausedAt = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    if (!app.onboarded) return const OnboardingScreen();
    if (app.lockEnabled && app.pinHash != null && !_unlocked) {
      return LockScreen(onUnlocked: () => setState(() => _unlocked = true));
    }
    return const HomeShell();
  }
}
