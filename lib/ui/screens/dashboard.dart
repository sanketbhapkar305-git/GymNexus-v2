import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repository.dart';
import '../../logic/calc.dart';
import '../../services/share_export.dart';
import '../format.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'enquiries.dart';
import 'shell.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final pal = context.pal;
    final loc = app.allLocations ? null : app.locationId;
    final today = todayEpoch();
    final views = app.viewsFor(loc);
    final active = views.where((v) => v.status == MemberStatus.active || v.status == MemberStatus.expiring).length;
    final overdue = views.where((v) => v.status == MemberStatus.overdue).toList();
    final overdueAmt = overdue.fold<double>(0, (a, v) => a + v.dueAmount);
    final expiring = views.where((v) => v.status == MemberStatus.expiring).length;
    final checkins = app.attendanceOn(loc, today).length;
    final mStart = monthStart(today);
    final thisMonth = app.collected(loc, mStart, today + 1);
    final lastMonthSamePeriod = app.collected(loc, monthStart(today, -1), mStart);
    final pct = pctChange(thisMonth, lastMonthSamePeriod);
    final months = List.generate(6, (i) => monthStart(today, i - 5));
    final values = [
      for (var i = 0; i < 6; i++) app.collected(loc, months[i], i == 5 ? today + 1 : months[i + 1])
    ];
    final bdays = views.where((v) {
      final d = v.member.dob;
      if (d == null) return false;
      final dd = fromEpochDay(d), t = fromEpochDay(today);
      return dd.day == t.day && dd.month == t.month;
    }).toList();
    final enq = app.enquiries.where((e) =>
        (loc == null || e.locationId == loc) &&
        e.status != 'Converted' &&
        e.status != 'Lost' &&
        e.followUpDate != null &&
        e.followUpDate! <= today);
    final trialsToday = app.enquiries.where((e) =>
        (loc == null || e.locationId == loc) &&
        e.trialDateTime != null &&
        epochDay(DateTime.fromMillisecondsSinceEpoch(e.trialDateTime!)) == today);
    final shell = HomeShell.of(context);

    return Scaffold(
      body: Column(children: [
        // Navy header
        Container(
          color: GX.navy,
          padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).padding.top + 8, 16, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const GymLogo(),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(app.profile?.name ?? 'GymNexus',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16)),
                  const SizedBox(height: 3),
                  const LocationSwitcher(dark: true, allowAll: true),
                ]),
              ),
              IconButton(
                tooltip: 'Due alerts',
                onPressed: () => shell?.goTab(3),
                icon: const Icon(Icons.notifications_rounded, color: Colors.white),
              ),
            ]),
            const SizedBox(height: 14),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Collected this month',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 11)),
                  Text(maskMoney(context, thisMonth),
                      style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w700)),
                ]),
              ),
              if (pct != null)
                Pill('${pct >= 0 ? '▲' : '▼'} ${pct.abs().toStringAsFixed(0)}% vs ${fmtMonthShort(monthStart(today, -1))}',
                    bg: (pct >= 0 ? const Color(0xFF4DB98D) : const Color(0xFFE4707A)).withValues(alpha: 0.25),
                    fg: pct >= 0 ? const Color(0xFF9FE3C4) : const Color(0xFFFFB4B9)),
            ]),
          ]),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: app.load,
            child: ListView(padding: const EdgeInsets.fromLTRB(14, 12, 14, 20), children: [
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 9,
                crossAxisSpacing: 9,
                childAspectRatio: 1.75,
                children: [
                  StatTile(
                      icon: Icons.groups_rounded,
                      value: active,
                      label: 'Active members',
                      gradient: GX.gLav,
                      onTap: () => shell?.goMembers('Active')),
                  StatTile(
                      icon: Icons.error_rounded,
                      value: overdue.length,
                      label: 'Overdue · ${maskMoney(context, overdueAmt)}',
                      gradient: GX.gCoral,
                      onTap: () => shell?.goMembers('Overdue')),
                  StatTile(
                      icon: Icons.schedule_rounded,
                      value: expiring,
                      label: 'Expiring in 7 days',
                      gradient: GX.gPeach,
                      onTap: () => shell?.goMembers('Expiring')),
                  StatTile(
                      icon: Icons.how_to_reg_rounded,
                      value: checkins,
                      label: 'Check-ins today',
                      gradient: GX.gMint,
                      onTap: () => shell?.goTab(2)),
                ],
              ),
              const SizedBox(height: 10),
              GxCard(
                child: Column(children: [
                  Row(children: [
                    const Text('Collections', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                    const Spacer(),
                    Text('Last 6 months', style: TextStyle(fontSize: 11, color: pal.muted)),
                  ]),
                  const SizedBox(height: 8),
                  BarChart(values: app.hideRevenue ? List.filled(6, 0) : values, labels: months.map(fmtMonthShort).toList(), height: 80),
                ]),
              ),
              const SizedBox(height: 10),
              GxCard(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                child: Row(children: [
                  softIcon(context, Icons.cake_rounded, Soft.peach(context)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(bdays.isEmpty ? 'No birthdays today' : '${bdays.length} birthday${bdays.length == 1 ? '' : 's'} today',
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                      Text(bdays.isEmpty ? 'Add date of birth to members to get reminders' : bdays.map((b) => b.member.name).join(', '),
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: pal.muted)),
                    ]),
                  ),
                  if (bdays.isNotEmpty)
                    FilledButton(
                      style: FilledButton.styleFrom(
                          backgroundColor: GX.whatsapp,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6)),
                      onPressed: () => _wish(context, app, bdays.map((b) => (b.member.name, b.member.phone)).toList()),
                      child: const Text('Wish'),
                    ),
                ]),
              ),
              const SizedBox(height: 10),
              GxCard(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const EnquiriesScreen())),
                child: Row(children: [
                  softIcon(context, Icons.person_search_rounded, Soft.sky(context)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${enq.length} enquiry follow-up${enq.length == 1 ? '' : 's'}',
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                      Text('${trialsToday.length} trial session${trialsToday.length == 1 ? '' : 's'} today',
                          style: TextStyle(fontSize: 11, color: pal.muted)),
                    ]),
                  ),
                  Icon(Icons.chevron_right_rounded, color: pal.muted),
                ]),
              ),
            ]),
          ),
        ),
      ]),
    );
  }

  Future<void> _wish(BuildContext context, AppState app, List<(String, String)> people) async {
    final tpl = app.profile?.birthdayTemplate ?? defaultBirthdayTemplate;
    await sendSequential(context, people.map((p) {
      return (p.$1, p.$2, fillTemplate(tpl, {'name': p.$1, 'gym': app.profile?.name ?? ''}));
    }).toList());
  }
}

/// Opens WhatsApp chats one by one with a "Next" dialog between them.
Future<void> sendSequential(BuildContext context, List<(String name, String phone, String text)> items) async {
  for (var i = 0; i < items.length; i++) {
    final it = items[i];
    if (i > 0) {
      if (!context.mounted) return;
      final go = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (c) => AlertDialog(
          title: Text('Next: ${it.$1}'),
          content: Text('Message ${i + 1} of ${items.length}. Open WhatsApp for ${it.$1}?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Stop')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Next')),
          ],
        ),
      );
      if (go != true) return;
    }
    final ok = await Messaging.whatsapp(it.$2, it.$3);
    if (!ok && context.mounted) snack(context, 'Could not open WhatsApp', error: true);
  }
}
