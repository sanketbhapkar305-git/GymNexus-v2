// Fills message templates for a member and sends sequential WhatsApp batches.
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../data/repository.dart';
import '../logic/calc.dart';
import '../services/share_export.dart';
import 'format.dart';

String messageFor(AppState app, MemberView v, String template) {
  final loc = app.locationById(v.member.locationId);
  final status = switch (v.status) {
    MemberStatus.overdue => 'overdue',
    MemberStatus.expiring => 'expiring in ${v.daysLeft} day${v.daysLeft == 1 ? '' : 's'}',
    MemberStatus.frozen => 'frozen',
    MemberStatus.noPlan => 'not active',
    MemberStatus.active => 'active',
  };
  return fillTemplate(template, {
    'name': v.member.name,
    'plan': v.current?.planName ?? 'membership',
    'gym': app.profile?.name ?? 'our gym',
    'location': loc?.name ?? '',
    'status': status,
    'date': v.current == null ? '-' : fmtDay(v.current!.endDate),
    'due': app.money(v.dueAmount),
  });
}

/// Opens WhatsApp for each member one by one with a "Next" dialog in between.
Future<void> sendSequential(BuildContext context, List<MemberView> list, String template) async {
  final app = context.read<AppState>();
  for (var i = 0; i < list.length; i++) {
    final v = list[i];
    await Messaging.whatsapp(v.member.phone, messageFor(app, v, template));
    if (!context.mounted) return;
    if (i == list.length - 1) break;
    final next = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (c) => AlertDialog(
        title: Text('Sent ${i + 1} of ${list.length}'),
        content: Text('Next: ${list[i + 1].member.name}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Stop')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Next')),
        ],
      ),
    );
    if (next != true) break;
  }
}
