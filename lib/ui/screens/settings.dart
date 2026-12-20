import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/backup.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import '../../logic/calc.dart';
import '../../main.dart' show rescheduleDaily;
import '../../services/app_lock.dart';
import '../../services/notifications.dart';
import '../../services/share_export.dart';
import '../format.dart';
import '../theme.dart';
import '../widgets/common.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final pal = context.pal;
    final time = TimeOfDay(hour: app.notifyHour, minute: app.notifyMinute);
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(padding: const EdgeInsets.fromLTRB(14, 12, 14, 32), children: [
        const SectionTitle('Appearance'),
        GxCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Theme', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<ThemeMode>(
                segments: const [
                  ButtonSegment(value: ThemeMode.light, label: Text('Light'), icon: Icon(Icons.light_mode_rounded)),
                  ButtonSegment(value: ThemeMode.dark, label: Text('Dark'), icon: Icon(Icons.dark_mode_rounded)),
                  ButtonSegment(
                      value: ThemeMode.system, label: Text('System'), icon: Icon(Icons.brightness_auto_rounded)),
                ],
                selected: {app.themeMode},
                onSelectionChanged: (s) => app.setThemeMode(s.first),
              ),
            ),
          ]),
        ),
        const SectionTitle('Privacy & security'),
        GxCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(children: [
            SwitchListTile(
              secondary: const Icon(Icons.lock_rounded),
              title: const Text('App lock (PIN)'),
              subtitle: const Text('Ask for PIN when opening the app'),
              value: app.lockEnabled && app.pinHash != null,
              onChanged: (v) async {
                if (v) {
                  final pin = await _askNewPin(context);
                  if (pin != null) await app.setLock(enabled: true, pinHash: hashPin(pin));
                } else {
                  await app.setLock(enabled: false, biometric: false);
                }
              },
            ),
            SwitchListTile(
              secondary: const Icon(Icons.fingerprint_rounded),
              title: const Text('Fingerprint / Face ID'),
              subtitle: const Text('Unlock with biometrics (PIN stays as fallback)'),
              value: app.biometricEnabled,
              onChanged: !(app.lockEnabled && app.pinHash != null)
                  ? null
                  : (v) async {
                      if (v) {
                        final ok = await AppLockService.biometricsAvailable();
                        if (!ok) {
                          if (context.mounted) snack(context, 'Biometrics not available on this device', error: true);
                          return;
                        }
                        final auth = await AppLockService.authenticate();
                        if (!auth) return;
                      }
                      await app.setLock(enabled: true, biometric: v);
                    },
            ),
            SwitchListTile(
              secondary: const Icon(Icons.visibility_off_rounded),
              title: const Text('Hide revenue'),
              subtitle: const Text('Mask amounts on the dashboard'),
              value: app.hideRevenue,
              onChanged: app.setHideRevenue,
            ),
          ]),
        ),
        const SectionTitle('Notifications'),
        GxCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(children: [
            SwitchListTile(
              secondary: const Icon(Icons.notifications_active_rounded),
              title: const Text('Daily due alert'),
              subtitle: const Text('Overdue & expiring summary for all locations'),
              value: app.notifyEnabled,
              onChanged: (v) async {
                if (v) await NotificationService.instance.requestPermission();
                await app.setNotify(enabled: v);
                await rescheduleDaily(app);
              },
            ),
            ListTile(
              leading: const Icon(Icons.schedule_rounded),
              title: const Text('Alert time'),
              trailing: Text(time.format(context), style: TextStyle(fontWeight: FontWeight.w700, color: pal.primary)),
              enabled: app.notifyEnabled,
              onTap: () async {
                final t = await showTimePicker(context: context, initialTime: time);
                if (t == null) return;
                await NotificationService.instance.requestPermission();
                await app.setNotify(hour: t.hour, minute: t.minute);
                await rescheduleDaily(app);
                if (context.mounted) snack(context, 'Daily alert set for ${t.format(context)}');
              },
            ),
          ]),
        ),
        const SectionTitle('Messages'),
        GxCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: ListTile(
            leading: const Icon(Icons.chat_rounded),
            title: const Text('Message templates'),
            subtitle: const Text('Due reminder, expiry, birthday, welcome'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TemplatesScreen())),
          ),
        ),
        const SectionTitle('Data'),
        GxCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: ListTile(
            leading: const Icon(Icons.backup_rounded),
            title: const Text('Backup & restore'),
            subtitle: const Text('Save backup (choose Google Drive) · restore v1 or v2 file'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BackupScreen())),
          ),
        ),
        const SizedBox(height: 16),
        Center(child: Text('GymNexus 2.0.0', style: TextStyle(color: pal.muted, fontSize: 12))),
      ]),
    );
  }
}

Future<String?> _askNewPin(BuildContext context) async {
  final a = TextEditingController();
  final b = TextEditingController();
  String? err;
  return showDialog<String>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, setS) => AlertDialog(
        title: const Text('Set a 4–6 digit PIN'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
              controller: a,
              obscureText: true,
              keyboardType: TextInputType.number,
              maxLength: 6,
              decoration: const InputDecoration(labelText: 'PIN')),
          const SizedBox(height: 8),
          TextField(
              controller: b,
              obscureText: true,
              keyboardType: TextInputType.number,
              maxLength: 6,
              decoration: InputDecoration(labelText: 'Confirm PIN', errorText: err)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              final p = a.text.trim();
              if (!RegExp(r'^\d{4,6}$').hasMatch(p)) {
                setS(() => err = 'PIN must be 4–6 digits');
              } else if (p != b.text.trim()) {
                setS(() => err = 'PINs do not match');
              } else {
                Navigator.pop(c, p);
              }
            },
            child: const Text('Save PIN'),
          ),
        ],
      ),
    ),
  );
}

class TemplatesScreen extends StatefulWidget {
  const TemplatesScreen({super.key});
  @override
  State<TemplatesScreen> createState() => _TemplatesScreenState();
}

class _TemplatesScreenState extends State<TemplatesScreen> {
  late final BusinessProfile p = context.read<AppState>().profile ?? BusinessProfile();
  late final due = TextEditingController(text: p.dueTemplate);
  late final exp = TextEditingController(text: p.expiryTemplate);
  late final bday = TextEditingController(text: p.birthdayTemplate);
  late final wel = TextEditingController(text: p.welcomeTemplate);

  Widget _field(String label, TextEditingController c, String def) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: c,
          minLines: 3,
          maxLines: 6,
          decoration: InputDecoration(
            labelText: label,
            alignLabelWithHint: true,
            suffixIcon: IconButton(
                tooltip: 'Reset to default', icon: const Icon(Icons.restart_alt_rounded), onPressed: () => c.text = def),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Message templates')),
      bottomNavigationBar: SaveBar(
        label: 'Save templates',
        onPressed: () async {
          final app = context.read<AppState>();
          p.dueTemplate = due.text.trim().isEmpty ? defaultDueTemplate : due.text;
          p.expiryTemplate = exp.text.trim().isEmpty ? defaultExpiryTemplate : exp.text;
          p.birthdayTemplate = bday.text.trim().isEmpty ? defaultBirthdayTemplate : bday.text;
          p.welcomeTemplate = wel.text.trim().isEmpty ? defaultWelcomeTemplate : wel.text;
          await app.saveProfile(p);
          if (context.mounted) {
            snack(context, 'Templates saved');
            Navigator.pop(context);
          }
        },
      ),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        GxCard(
          color: context.pal.primaryS,
          child: Text('Placeholders: {name} {plan} {gym} {location} {status} {date} {due}',
              style: TextStyle(color: context.pal.primaryD, fontWeight: FontWeight.w600, fontSize: 12.5)),
        ),
        const SizedBox(height: 12),
        _field('Due reminder', due, defaultDueTemplate),
        _field('Expiry reminder', exp, defaultExpiryTemplate),
        _field('Birthday wish', bday, defaultBirthdayTemplate),
        _field('Welcome message', wel, defaultWelcomeTemplate),
      ]),
    );
  }
}

class BackupScreen extends StatefulWidget {
  const BackupScreen({super.key});
  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  bool busy = false;

  Future<void> _run(Future<void> Function() f) async {
    setState(() => busy = true);
    try {
      await f();
    } catch (e) {
      if (mounted) snack(context, 'Failed: $e', error: true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _restoreText(String text) async {
    final app = context.read<AppState>();
    final ParsedBackup parsed;
    try {
      parsed = parseBackup(text);
    } on BackupFormatException catch (e) {
      if (mounted) snack(context, e.message, error: true);
      return;
    }
    if (!mounted) return;
    final ok = await confirm(
      context,
      'Replace all data?',
      'This ${parsed.version == 1 ? 'GymNexus v1' : 'GymNexus v2'} backup contains '
          '${parsed.count('locations')} locations, ${parsed.count('members')} members, '
          '${parsed.count('subscriptions')} subscriptions and ${parsed.count('payments')} payments.\n\n'
          'All data currently in this app will be replaced. Photos and logo are not included in backups.',
      ok: 'Replace & restore',
      danger: true,
    );
    if (!ok) return;
    await app.replaceAllData(parsed.tables);
    if (mounted) snack(context, 'Restored ${parsed.count('members')} members');
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final pal = context.pal;
    final last = app.lastAutoBackupMs;
    return Scaffold(
      appBar: AppBar(title: const Text('Backup & restore')),
      body: AbsorbPointer(
        absorbing: busy,
        child: ListView(padding: const EdgeInsets.fromLTRB(14, 12, 14, 32), children: [
          if (busy) const LinearProgressIndicator(),
          GxCard(
            gradient: GX.gLav,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Back up now',
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16)),
              const SizedBox(height: 4),
              Text(
                  'Exports all locations, members, plans, payments, attendance, enquiries and expenses as one JSON file. '
                  'Choose Google Drive in the share sheet to keep a copy in the cloud.',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 12.5)),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: GX.primaryD),
                    onPressed: () => _run(() => BackupService.shareBackup(app)),
                    icon: const Icon(Icons.add_to_drive_rounded),
                    label: const Text('Save backup (choose Google Drive)'),
                  ),
                ),
              ]),
              const SizedBox(height: 6),
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: Colors.white),
                onPressed: () => _run(() async {
                  final ok = await BackupService.saveBackupAs(app);
                  if (ok && context.mounted) snack(context, 'Backup saved');
                }),
                icon: const Icon(Icons.save_alt_rounded),
                label: const Text('Save to a folder…'),
              ),
            ]),
          ),
          const SizedBox(height: 12),
          GxCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Restore', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              const SizedBox(height: 4),
              Text('Pick a GymNexus backup (.json). Works with v2 backups and with backups from the old v1 app.',
                  style: TextStyle(color: pal.muted, fontSize: 12.5)),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => _run(() async {
                  final text = await BackupService.pickBackupText();
                  if (text != null) await _restoreText(text);
                }),
                icon: const Icon(Icons.restore_rounded),
                label: const Text('Restore from file'),
              ),
            ]),
          ),
          const SizedBox(height: 12),
          const SectionTitle('Automatic local copies'),
          GxCard(
            child: FutureBuilder(
              future: BackupService.autoBackups(),
              builder: (c, snap) {
                final files = snap.data ?? const [];
                return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(
                      'A copy is saved on this phone once a day when the app opens (last 7 kept). '
                      'These stay on the device — use "Save backup" for Google Drive.',
                      style: TextStyle(color: pal.muted, fontSize: 12.5)),
                  const SizedBox(height: 6),
                  Text(last == null ? 'No automatic copy yet' : 'Last copy: ${fmtDateTime(last)}',
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  for (final f in files)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.description_rounded),
                      title: Text(f.uri.pathSegments.last, style: const TextStyle(fontSize: 12.5)),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        IconButton(
                            tooltip: 'Share',
                            icon: const Icon(Icons.ios_share_rounded),
                            onPressed: () => _run(() => Exporter.shareFile(f, mime: 'application/json'))),
                        IconButton(
                            tooltip: 'Restore',
                            icon: const Icon(Icons.restore_rounded),
                            onPressed: () => _run(() async => _restoreText(await f.readAsString()))),
                      ]),
                    ),
                ]);
              },
            ),
          ),
          const SizedBox(height: 12),
          GxCard(
            color: pal.soft,
            child: Text(
              'Moving from GymNexus v1? In v1 open Settings → Backup and save the file, then here tap '
              '"Restore from file" and pick it. Member codes (GNX-0001…) are generated automatically. '
              'Today: ${fmtDay(todayEpoch())}.',
              style: TextStyle(fontSize: 12.5, color: pal.ink),
            ),
          ),
        ]),
      ),
    );
  }
}
