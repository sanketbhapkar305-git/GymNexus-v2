import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/models.dart';
import '../../data/repository.dart';
import '../../logic/calc.dart';
import '../../services/share_export.dart';
import '../format.dart';
import '../messages.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'members.dart';

class DuesScreen extends StatefulWidget {
  const DuesScreen({super.key});
  @override
  State<DuesScreen> createState() => _DuesScreenState();
}

class _DuesScreenState extends State<DuesScreen> {
  int tab = 0;
  int window = 7;

  List<MemberView> _list(AppState app, int t) {
    final views = app.viewsFor(app.locationId);
    final today = todayEpoch();
    switch (t) {
      case 0: // overdue: expired within last 30 days or with balance
        return views.where((v) => v.status == MemberStatus.overdue && (today - v.current!.endDate <= 30 || v.balance > 0)).toList()
          ..sort((a, b) => a.daysLeft.compareTo(b.daysLeft));
      case 1:
        return views
            .where((v) =>
                v.current != null &&
                v.current!.status != subFrozen &&
                v.daysLeft >= 0 &&
                v.daysLeft <= window)
            .toList()
          ..sort((a, b) => a.daysLeft.compareTo(b.daysLeft));
      case 2:
        return views.where((v) => v.partPaid).toList()..sort((a, b) => b.balance.compareTo(a.balance));
      default: // expired > 30 days, no balance
        return views.where((v) => v.status == MemberStatus.overdue && today - v.current!.endDate > 30 && v.balance == 0).toList()
          ..sort((a, b) => b.daysLeft.compareTo(a.daysLeft));
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final pal = context.pal;
    final lists = [for (var i = 0; i < 4; i++) _list(app, i)];
    final list = lists[tab];
    final total = list.fold<double>(0, (a, v) => a + (tab == 1 ? (v.current?.amount ?? 0) : v.dueAmount));
    const names = ['Overdue', 'Expiring', 'Part paid', 'Expired'];
    final banner = [GX.gCoral, GX.gPeach, [GX.butter, const Color(0xFFA67A18)], GX.gSky][tab];
    final bannerLabel = ['Total overdue', 'Renewals due (plan value)', 'Balance pending', 'Lapsed members value'][tab];
    final tpl = tab == 1 ? (app.profile?.expiryTemplate ?? defaultExpiryTemplate) : (app.profile?.dueTemplate ?? defaultDueTemplate);
    return Scaffold(
      appBar: AppBar(
        title: const ScopedTitle('Dues'),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.ios_share_rounded),
            tooltip: 'Export',
            onSelected: (f) => _export(app, list, names[tab], f),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'xlsx', child: Text('Export Excel (.xlsx)')),
              PopupMenuItem(value: 'csv', child: Text('Export CSV')),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
        children: [
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(color: pal.card, borderRadius: BorderRadius.circular(14)),
            child: Row(children: [
              for (var i = 0; i < 4; i++)
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => setState(() => tab = i),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                          color: tab == i ? pal.primaryS : null, borderRadius: BorderRadius.circular(10)),
                      child: Text('${names[i]} ${lists[i].length}',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontSize: 11.5, fontWeight: FontWeight.w700, color: tab == i ? pal.primaryD : pal.muted)),
                    ),
                  ),
                ),
            ]),
          ),
          if (tab == 1) ...[
            const SizedBox(height: 8),
            Row(children: [
              Text('Within', style: TextStyle(color: pal.muted, fontSize: 12)),
              const SizedBox(width: 8),
              for (final w in [7, 15, 30])
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text('$w days',
                        style: TextStyle(color: window == w ? Theme.of(context).colorScheme.onPrimary : pal.ink)),
                    selected: window == w,
                    onSelected: (_) => setState(() => window = w),
                  ),
                ),
            ]),
          ],
          const SizedBox(height: 10),
          GxCard(
            gradient: banner,
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(bannerLabel, style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 11)),
                  Text(maskMoney(context, total),
                      style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w700)),
                ]),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: banner.last),
                onPressed: list.isEmpty ? null : () => sendSequential(context, list, tpl),
                icon: const Icon(Icons.campaign_rounded, size: 18),
                label: const Text('Remind all'),
              ),
            ]),
          ),
          const SizedBox(height: 10),
          if (list.isEmpty)
            const EmptyState(icon: Icons.celebration_rounded, text: 'Nothing here. All clear!')
          else
            GxCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: Column(children: [
                for (var i = 0; i < list.length; i++) ...[
                  if (i > 0) const Divider(),
                  MemberRow(
                    view: list[i],
                    subtitle: _sub(app, list[i]),
                    subtitleColor: tab == 0 ? GX.coral : (tab == 1 ? GX.peach : null),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      softIcon(context, Icons.chat_rounded, Soft.mint(context),
                          tooltip: 'WhatsApp',
                          onTap: () => Messaging.whatsapp(list[i].member.phone, messageFor(app, list[i], tpl))),
                      const SizedBox(width: 6),
                      softIcon(context, Icons.sms_rounded, Soft.sky(context),
                          tooltip: 'SMS', onTap: () => Messaging.sms(list[i].member.phone, messageFor(app, list[i], tpl))),
                      const SizedBox(width: 6),
                      softIcon(context, Icons.call_rounded, Soft.lav(context),
                          tooltip: 'Call', onTap: () => Messaging.call(list[i].member.phone)),
                    ]),
                  ),
                ]
              ]),
            ),
        ],
      ),
    );
  }

  String _sub(AppState app, MemberView v) {
    switch (tab) {
      case 0:
        final d = -v.daysLeft;
        return '${app.money(v.dueAmount)} · $d day${d == 1 ? '' : 's'} overdue';
      case 1:
        return v.daysLeft == 0 ? 'Expires today · ${v.current!.planName}' : 'In ${v.daysLeft} days · ${fmtDay(v.current!.endDate)}';
      case 2:
        return 'Paid ${app.money(v.paidOnCurrent)} · due ${app.money(v.balance)}';
      default:
        return 'Ended ${fmtDay(v.current!.endDate)}';
    }
  }

  Future<void> _export(AppState app, List<MemberView> list, String name, String fmt) async {
    final rows = <List<Object?>>[
      ['Member ID', 'Name', 'Phone', 'Plan', 'End date', 'Status', 'Paid', 'Balance'],
      for (final v in list)
        [
          v.member.memberCode,
          v.member.name,
          v.member.phone,
          v.current?.planName ?? '',
          v.current == null ? '' : fmtDay(v.current!.endDate),
          statusLabel(v.status),
          v.paidOnCurrent,
          v.balance,
        ]
    ];
    final file = 'GymNexus-dues-${name.replaceAll(' ', '-')}-${app.locationName}';
    if (fmt == 'csv') {
      await Exporter.shareCsv(file, rows);
    } else {
      await Exporter.shareXlsx(file, rows);
    }
  }
}
