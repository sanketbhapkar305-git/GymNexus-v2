import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/models.dart';
import '../../data/repository.dart';
import '../../logic/calc.dart';
import '../format.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'import_members.dart';
import 'member_form.dart';
import 'member_profile.dart';

const memberFilters = ['All', 'Active', 'Expiring', 'Overdue', 'Part paid', 'Frozen', 'No plan', 'Inactive'];

bool matchesFilter(MemberView v, String f) => switch (f) {
      'Active' => v.member.active && v.status == MemberStatus.active,
      'Expiring' => v.member.active && v.status == MemberStatus.expiring,
      'Overdue' => v.member.active && v.status == MemberStatus.overdue,
      'Part paid' => v.member.active && v.partPaid,
      'Frozen' => v.member.active && v.status == MemberStatus.frozen,
      'No plan' => v.member.active && v.status == MemberStatus.noPlan,
      'Inactive' => !v.member.active,
      _ => v.member.active,
    };

class MembersScreen extends StatefulWidget {
  const MembersScreen({super.key, this.initialFilter});
  final String? initialFilter;
  @override
  State<MembersScreen> createState() => _MembersScreenState();
}

class _MembersScreenState extends State<MembersScreen> {
  late String filter = widget.initialFilter ?? 'All';
  String q = '';
  bool sortByEnd = false;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final all = app.viewsFor(app.locationId, includeInactive: true);
    final counts = {for (final f in memberFilters) f: all.where((v) => matchesFilter(v, f)).length};
    final ql = q.trim().toLowerCase();
    final qd = digitsOnly(q);
    var list = all.where((v) => matchesFilter(v, filter)).where((v) {
      if (ql.isEmpty) return true;
      return v.member.name.toLowerCase().contains(ql) ||
          v.member.memberCode.toLowerCase().contains(ql) ||
          (qd.isNotEmpty && digitsOnly(v.member.phone).contains(qd));
    }).toList();
    if (sortByEnd) {
      list.sort((a, b) => (a.current?.endDate ?? 1 << 30).compareTo(b.current?.endDate ?? 1 << 30));
    }
    return Scaffold(
      appBar: AppBar(
        title: const ScopedTitle('Members'),
        actions: [
          IconButton(
              tooltip: 'Import Excel / CSV',
              icon: const Icon(Icons.upload_file_rounded),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ImportMembersScreen()))),
          IconButton(
              tooltip: sortByEnd ? 'Sort by name' : 'Sort by end date',
              icon: Icon(sortByEnd ? Icons.sort_by_alpha_rounded : Icons.sort_rounded),
              onPressed: () => setState(() => sortByEnd = !sortByEnd)),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MemberFormScreen())),
        icon: const Icon(Icons.person_add_rounded),
        label: const Text('Add member', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 96),
        children: [
          TextField(
            decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search_rounded), hintText: 'Search name, phone or member ID'),
            onChanged: (v) => setState(() => q = v),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final f in memberFilters)
                  if (f == 'All' || counts[f]! > 0 || f == filter)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text('$f ${counts[f]}',
                            style: TextStyle(
                                color: f == filter ? Theme.of(context).colorScheme.onPrimary : context.pal.ink,
                                fontWeight: FontWeight.w600)),
                        selected: f == filter,
                        onSelected: (_) => setState(() => filter = f),
                      ),
                    ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          if (list.isEmpty)
            EmptyState(
                icon: Icons.groups_rounded,
                text: all.isEmpty ? 'No members yet. Tap "Add member" or import from Excel.' : 'No members match.')
          else
            GxCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: Column(children: [
                for (var i = 0; i < list.length; i++) ...[
                  if (i > 0) const Divider(),
                  MemberRow(view: list[i]),
                ]
              ]),
            ),
        ],
      ),
    );
  }
}

String memberSubtitle(AppState app, MemberView v) {
  final c = v.current;
  if (c == null) return 'No plan · joined ${fmtDay(v.member.joinDate)}';
  if (v.status == MemberStatus.frozen) return '${c.planName} · frozen since ${fmtDayShort(c.frozenOn ?? c.endDate)}';
  if (v.partPaid) return '${c.planName} · part paid · due ${app.money(v.balance)}';
  if (v.status == MemberStatus.overdue) return '${c.planName} · ended ${fmtDay(c.endDate)}';
  return '${c.planName} · ends ${fmtDay(c.endDate)}';
}

class MemberRow extends StatelessWidget {
  const MemberRow({super.key, required this.view, this.trailing, this.subtitle, this.subtitleColor});
  final MemberView view;
  final Widget? trailing;
  final String? subtitle;
  final Color? subtitleColor;
  @override
  Widget build(BuildContext context) {
    final app = context.read<AppState>();
    final v = view;
    final chip = !v.member.active
        ? const StatusChip(MemberStatus.noPlan, label: 'Inactive')
        : v.status == MemberStatus.expiring && !v.partPaid
            ? StatusChip(v.status, label: v.daysLeft <= 0 ? 'Today' : '${v.daysLeft} day${v.daysLeft == 1 ? '' : 's'}')
            : StatusChip(v.status, partPaid: v.partPaid);
    return InkWell(
      onTap: () => Navigator.push(
          context, MaterialPageRoute(builder: (_) => MemberProfileScreen(memberId: v.member.id!))),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(children: [
          Avatar(name: v.member.name, photoPath: v.member.photoPath),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(v.member.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
              Text(subtitle ?? memberSubtitle(app, v),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 11.5,
                      color: subtitleColor ?? context.pal.muted,
                      fontWeight: subtitleColor == null ? FontWeight.w400 : FontWeight.w600)),
            ]),
          ),
          const SizedBox(width: 6),
          trailing ?? chip,
        ]),
      ),
    );
  }
}
