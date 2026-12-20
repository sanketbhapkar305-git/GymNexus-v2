import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repository.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'admin_screens.dart';
import 'broadcast.dart';
import 'enquiries.dart';
import 'expenses.dart';
import 'import_members.dart';
import 'reports.dart';
import 'settings.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final pal = context.pal;
    void go(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));
    final items = <(IconData, String, (Color, Color), Widget)>[
      (Icons.person_search_rounded, 'Enquiries', Soft.sky(context), const EnquiriesScreen()),
      (Icons.account_balance_wallet_rounded, 'Expenses', Soft.peach(context), const ExpensesScreen()),
      (Icons.insights_rounded, 'Reports', Soft.lav(context), const ReportsScreen()),
      (Icons.sports_rounded, 'Trainers & PT', Soft.mint(context), const TrainersScreen()),
      (Icons.card_membership_rounded, 'Plans', Soft.butter(context), const PlansScreen()),
      (Icons.campaign_rounded, 'Broadcast', Soft.coral(context), const BroadcastScreen()),
      (Icons.location_on_rounded, 'Locations', Soft.sky(context), const LocationsScreen()),
      (Icons.upload_file_rounded, 'Import Excel', Soft.mint(context), const ImportMembersScreen()),
      (Icons.monitor_weight_rounded, 'Body progress', Soft.peach(context), const BodyProgressListScreen()),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('More')),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        GxCard(
          onTap: () => go(const BusinessProfileScreen()),
          child: Row(children: [
            const GymLogo(size: 48),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(app.profile?.name ?? '', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                Text('${app.profile?.ownerName ?? ''} · ${app.locations.length} location${app.locations.length == 1 ? '' : 's'}',
                    style: TextStyle(fontSize: 12, color: pal.muted)),
              ]),
            ),
            Icon(Icons.edit_rounded, color: pal.muted),
          ]),
        ),
        const SizedBox(height: 12),
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 1.15,
          children: [
            for (final it in items)
              GxCard(
                padding: const EdgeInsets.fromLTRB(6, 11, 6, 8),
                onTap: () => go(it.$4),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  IconBox(it.$1, bg: it.$3.$1, fg: it.$3.$2),
                  const SizedBox(height: 6),
                  Text(it.$2,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
                ]),
              ),
          ],
        ),
        const SizedBox(height: 12),
        GxCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(children: [
            ListTile(
              leading: softIcon(context, Icons.cloud_upload_rounded, Soft.lav(context)),
              title: const Text('Backup & restore', style: TextStyle(fontWeight: FontWeight.w600)),
              subtitle: const Text('Save backup (choose Google Drive) · restore v1/v2'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => go(const BackupScreen()),
            ),
            const Divider(),
            ListTile(
              leading: softIcon(context, Icons.settings_rounded, Soft.sky(context)),
              title: const Text('Settings', style: TextStyle(fontWeight: FontWeight.w600)),
              subtitle: const Text('Theme, app lock, templates, reminders'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => go(const SettingsScreen()),
            ),
          ]),
        ),
        const SizedBox(height: 16),
        Center(child: Text('GymNexus v2.0.0', style: TextStyle(color: pal.muted, fontSize: 12))),
      ]),
    );
  }
}
