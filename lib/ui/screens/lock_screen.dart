import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repository.dart';
import '../../services/app_lock.dart';
import '../theme.dart';

class LockScreen extends StatefulWidget {
  const LockScreen({super.key, required this.onUnlocked});
  final VoidCallback onUnlocked;
  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  String pin = '';
  String? error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _bio());
  }

  Future<void> _bio() async {
    final app = context.read<AppState>();
    if (!app.biometricEnabled) return;
    if (await AppLockService.authenticate()) widget.onUnlocked();
  }

  void _tap(String d) {
    final app = context.read<AppState>();
    setState(() {
      error = null;
      if (d == '<') {
        if (pin.isNotEmpty) pin = pin.substring(0, pin.length - 1);
        return;
      }
      if (pin.length < 6) pin += d;
    });
    if (pin.length >= 4 && hashPin(pin) == app.pinHash) {
      widget.onUnlocked();
    } else if (pin.length == 6) {
      setState(() {
        pin = '';
        error = 'Wrong PIN';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    Widget key(String d, {IconData? icon}) => SizedBox(
          width: 76,
          height: 64,
          child: TextButton(
            style: TextButton.styleFrom(foregroundColor: Colors.white, shape: const CircleBorder()),
            onPressed: () => d == 'bio' ? _bio() : _tap(d),
            child: icon != null
                ? Icon(icon, size: 26)
                : Text(d, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w600)),
          ),
        );
    return Scaffold(
      backgroundColor: GX.navy,
      body: SafeArea(
        child: Column(children: [
          const Spacer(),
          ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Image.asset('assets/images/gymnexus_icon.png', width: 72, height: 72)),
          const SizedBox(height: 14),
          Text(app.profile?.name ?? 'GymNexus',
              style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text(error ?? 'Enter PIN to unlock',
              style: TextStyle(color: error == null ? Colors.white70 : GX.coralS, fontWeight: FontWeight.w600)),
          const SizedBox(height: 18),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 0; i < 6; i++)
              Container(
                margin: const EdgeInsets.all(6),
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i < pin.length ? GX.brand : Colors.white24,
                ),
              ),
          ]),
          const Spacer(),
          for (final row in [
            ['1', '2', '3'],
            ['4', '5', '6'],
            ['7', '8', '9'],
          ])
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [for (final d in row) key(d)]),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            app.biometricEnabled ? key('bio', icon: Icons.fingerprint_rounded) : const SizedBox(width: 76),
            key('0'),
            key('<', icon: Icons.backspace_rounded),
          ]),
          const SizedBox(height: 24),
        ]),
      ),
    );
  }
}
