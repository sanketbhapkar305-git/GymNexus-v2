import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repository.dart';
import '../../services/notifications.dart';
import '../theme.dart';
import 'admin_screens.dart';

/// First launch: business profile → first location → home.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  int step = 0;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final hasProfile = app.profile != null && app.profile!.name.isNotEmpty;
    if (step == 0 && !hasProfile) return _welcome(context);
    if (!hasProfile) {
      return BusinessProfileScreen(onboarding: true, onSaved: () => setState(() => step = 2));
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Add your first location'), automaticallyImplyLeading: false),
      body: LocationForm(
        saveLabel: 'Save & start',
        onSaved: (_) => NotificationService.instance.requestPermission(),
      ),
    );
  }

  Widget _welcome(BuildContext context) => Scaffold(
        backgroundColor: GX.navy,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Spacer(),
              ClipRRect(
                  borderRadius: BorderRadius.circular(22),
                  child: Image.asset('assets/images/gymnexus_icon.png', width: 88, height: 88)),
              const SizedBox(height: 22),
              const Text('GymNexus',
                  style: TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              const Text('All your gyms, one connected hub',
                  style: TextStyle(color: GX.brand, fontSize: 16, fontWeight: FontWeight.w600)),
              const SizedBox(height: 18),
              for (final t in [
                'Members, plans, dues & receipts',
                'QR check-in and digital membership cards',
                'WhatsApp reminders, enquiries, expenses & profit',
                'Works offline — your data stays on this phone',
              ])
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(children: [
                    const Icon(Icons.check_circle_rounded, color: GX.brand, size: 18),
                    const SizedBox(width: 8),
                    Expanded(child: Text(t, style: const TextStyle(color: Colors.white70))),
                  ]),
                ),
              const Spacer(),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                      backgroundColor: GX.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                  onPressed: () => setState(() => step = 1),
                  child: const Text('Set up my gym', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                ),
              ),
              const SizedBox(height: 8),
              const Center(
                child: Text('Moving from v1? Set up, then Settings → Backup & restore.',
                    style: TextStyle(color: Colors.white54, fontSize: 12)),
              ),
            ]),
          ),
        ),
      );
}
