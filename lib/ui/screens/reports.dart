import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repository.dart';
import '../../logic/calc.dart';
import '../../services/share_export.dart';
import '../format.dart';
import '../theme.dart';
import '../widgets/common.dart';

class ReportsScreen extends StatelessWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final pal = context.pal;
    final loc = app.allLocations ? null : app.locationId;
    final today = todayEpoch();
    final months = [for (var i = -11; i <= 0; i++) monthStart(today, i)];
    final revenue = [for (final m in months) app.collected(loc, m, monthStart(m, 1))];
    final costs = [for (final m in months) app.spent(loc, m, monthStart(m, 1))];
    final newMembers = [
      for (final m in months)
        app.members
            .where((x) => (loc == null || x.locationId == loc) && x.joinDate >= m && x.joinDate < monthStart(m, 1))
            .length
            .toDouble()
    ];
    final visits = [
      for (final m in months)
        app.attendance
            .where((a) => (loc == null || a.locationId == loc) && a.day >= m && a.day < monthStart(m, 1))
            .length
            .toDouble()
    ];
    final mix = <String, int>{};
    for (final v in app.viewsFor(loc)) {
      if (v.current != null && v.status != MemberStatus.overdue) {
        mix[v.current!.planName] = (mix[v.current!.planName] ?? 0) + 1;
      }
    }
    final mixList = mix.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final last6 = months.sublist(6);
    final labels = last6.map(fmtMonthShort).toList();

    Widget chartCard(String title, List<double> vals, {Color? color, bool money = false}) {
      final six = vals.sublist(6);
      final total = six.fold<double>(0, (a, b) => a + b);
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: GxCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w700))),
              Text(money ? maskMoney(context, total) : '${total.round()}',
                  style: TextStyle(fontSize: 12, color: pal.muted, fontWeight: FontWeight.w600)),
            ]),
            const SizedBox(height: 8),
            app.hideRevenue && money
                ? Text('Hidden (Settings → Hide revenue)', style: TextStyle(color: pal.muted))
                : BarChart(values: six, labels: labels, height: 80, color: color),
          ]),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Reports'), actions: [
        IconButton(
          tooltip: 'Export',
          icon: const Icon(Icons.ios_share_rounded),
          onPressed: () {
            final rows = <List<Object?>>[
              ['Month', 'Revenue', 'Expenses', 'Profit', 'New members', 'Check-ins'],
              for (var i = 0; i < months.length; i++)
                [
                  fmtMonthYear(months[i]),
                  revenue[i].round(),
                  costs[i].round(),
                  (revenue[i] - costs[i]).round(),
                  newMembers[i].round(),
                  visits[i].round()
                ],
            ];
            Exporter.shareXlsx('GymNexus-report-${loc == null ? 'all' : app.locationName}', rows);
          },
        ),
      ]),
      body: ListView(padding: const EdgeInsets.fromLTRB(14, 12, 14, 24), children: [
        Align(alignment: Alignment.centerLeft, child: LocationSwitcher(allowAll: true)),
        const SizedBox(height: 10),
        chartCard('Revenue by month', revenue, money: true),
        chartCard('Expenses by month', costs, color: GX.peach.withValues(alpha: 0.6), money: true),
        chartCard('New members by month', newMembers, color: GX.mint.withValues(alpha: 0.6)),
        chartCard('Check-ins by month', visits, color: GX.sky.withValues(alpha: 0.6)),
        GxCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Plan mix (current members)', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            if (mixList.isEmpty)
              Text('No active plans yet', style: TextStyle(color: pal.muted))
            else
              Row(children: [
                Donut(values: mixList.map((e) => e.value.toDouble()).toList(), size: 100),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(children: [
                    for (var i = 0; i < mixList.length; i++)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(children: [
                          Container(
                              width: 9,
                              height: 9,
                              decoration: BoxDecoration(
                                  color: donutColors[i % donutColors.length], borderRadius: BorderRadius.circular(3))),
                          const SizedBox(width: 6),
                          Expanded(child: Text(mixList[i].key, style: const TextStyle(fontSize: 12))),
                          Text('${mixList[i].value}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                        ]),
                      ),
                  ]),
                ),
              ]),
          ]),
        ),
        const SizedBox(height: 10),
        GxCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Column(children: [
            for (var i = months.length - 1; i >= 0; i--) ...[
              if (i < months.length - 1) const Divider(),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Row(children: [
                  Expanded(child: Text(fmtMonthYear(months[i]), style: const TextStyle(fontWeight: FontWeight.w600))),
                  Text(maskMoney(context, revenue[i]), style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(width: 10),
                  SizedBox(
                      width: 70,
                      child: Text('${newMembers[i].round()} new',
                          textAlign: TextAlign.right, style: TextStyle(fontSize: 12, color: pal.muted))),
                ]),
              ),
            ],
          ]),
        ),
        if (last6.isEmpty) const SizedBox.shrink(),
      ]),
    );
  }
}
