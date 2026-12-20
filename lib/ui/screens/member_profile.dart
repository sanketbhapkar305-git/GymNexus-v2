import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/models.dart';
import '../../data/repository.dart';
import '../../logic/calc.dart';
import '../../services/receipts.dart';
import '../../services/share_export.dart';
import '../format.dart';
import '../messages.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'member_form.dart';
import 'membership_card.dart';

class MemberProfileScreen extends StatelessWidget {
  const MemberProfileScreen({super.key, required this.memberId});
  final int memberId;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final v = app.view(memberId);
    if (v == null) {
      return Scaffold(appBar: AppBar(), body: const EmptyState(icon: Icons.person_off_rounded, text: 'Member not found'));
    }
    final m = v.member;
    final pal = context.pal;
    final today = todayEpoch();
    final cur = v.current;
    final pays = app.paymentsOf(m.id!);
    final att = app.attendanceOf(m.id!);
    final monthStartDay = monthStart(today);
    final visitsMonth = att.where((a) => a.day >= monthStartDay).length;
    final streak = attendanceStreak(att.map((a) => a.day), today);
    final body = app.bodyOf(m.id!);
    final (chipBg, chipFg) = statusColors(v.status, partPaid: v.partPaid, dark: true);
    final chipText = switch (v.status) {
      MemberStatus.expiring => v.daysLeft <= 0 ? 'Expires today' : 'Expires in ${v.daysLeft} day${v.daysLeft == 1 ? '' : 's'}',
      MemberStatus.overdue => 'Expired ${-v.daysLeft} day${v.daysLeft == -1 ? '' : 's'} ago',
      MemberStatus.frozen => 'Frozen',
      MemberStatus.noPlan => 'No active plan',
      MemberStatus.active => v.partPaid ? 'Active · part paid' : 'Active · ${v.daysLeft} days left',
    };

    return Scaffold(
      body: Column(children: [
        Container(
          color: GX.navy,
          padding: EdgeInsets.fromLTRB(4, MediaQuery.of(context).padding.top, 8, 18),
          child: Column(children: [
            Row(children: [
              const BackButton(color: Colors.white),
              const Spacer(),
              IconButton(
                  color: Colors.white,
                  icon: const Icon(Icons.edit_rounded),
                  onPressed: () =>
                      Navigator.push(context, MaterialPageRoute(builder: (_) => MemberFormScreen(member: m)))),
              PopupMenuButton<String>(
                iconColor: Colors.white,
                onSelected: (s) => _menu(context, app, v, s),
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'move', child: Text('Move to another location')),
                  PopupMenuItem(value: 'active', child: Text(m.active ? 'Deactivate member' : 'Reactivate member')),
                  const PopupMenuItem(value: 'delete', child: Text('Delete member', style: TextStyle(color: GX.coral))),
                ],
              ),
            ]),
            Padding(
              padding: const EdgeInsets.only(left: 12, top: 4),
              child: Row(children: [
                Avatar(name: m.name, photoPath: m.photoPath, size: 56, border: true),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(m.name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 17)),
                    Text('ID ${m.memberCode} · Joined ${fmtDay(m.joinDate)}',
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 12)),
                    const SizedBox(height: 4),
                    Pill(m.active ? chipText : 'Inactive', bg: chipBg, fg: chipFg),
                  ]),
                ),
              ]),
            ),
          ]),
        ),
        Expanded(
          child: ListView(padding: const EdgeInsets.fromLTRB(14, 12, 14, 30), children: [
            Row(children: [
              Expanded(
                  child: OutlinedButton.icon(
                      onPressed: () => Messaging.call(m.phone),
                      icon: const Icon(Icons.call_rounded, size: 17),
                      label: const Text('Call'))),
              const SizedBox(width: 6),
              Expanded(
                  child: FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: GX.whatsapp, foregroundColor: Colors.white),
                      onPressed: () => Messaging.whatsapp(
                          m.phone,
                          messageFor(app, v,
                              v.status == MemberStatus.active ? app.profile!.welcomeTemplate : app.profile!.dueTemplate)),
                      icon: const Icon(Icons.chat_rounded, size: 17),
                      label: const Text('WhatsApp'))),
              const SizedBox(width: 6),
              Expanded(
                  child: OutlinedButton.icon(
                      onPressed: () => Navigator.push(
                          context, MaterialPageRoute(builder: (_) => MembershipCardScreen(memberId: m.id!))),
                      icon: const Icon(Icons.badge_rounded, size: 17),
                      label: const Text('Card'))),
            ]),
            const SizedBox(height: 10),
            _planCard(context, app, v),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: GxCard(
                  onTap: () => showBodySheet(context, m),
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Weight', style: TextStyle(fontSize: 11, color: pal.muted)),
                    Text(body.isEmpty ? '—' : '${body.last.weightKg.toStringAsFixed(1)} kg',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 20)),
                    Text(
                      body.length < 2
                          ? (body.isEmpty ? '+ Add measurement' : 'BMI ${body.last.bmiValue?.toStringAsFixed(1) ?? '—'}')
                          : '${body.last.weightKg <= body.first.weightKg ? '▼' : '▲'} ${(body.last.weightKg - body.first.weightKg).abs().toStringAsFixed(1)} kg since ${fmtMonthShort(body.first.date)}',
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: body.length >= 2 && body.last.weightKg > body.first.weightKg ? GX.peach : GX.mint),
                    ),
                  ]),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: GxCard(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Visits this month', style: TextStyle(fontSize: 11, color: pal.muted)),
                    Text('$visitsMonth', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 20)),
                    Text(streak > 0 ? '🔥 $streak-day streak' : 'No streak yet',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: pal.primary)),
                  ]),
                ),
              ),
            ]),
            SectionTitle('Payments',
                trailing: TextButton.icon(
                    onPressed: () => showPaymentSheet(context, m, cur),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Add'))),
            GxCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: pays.isEmpty
                  ? const Padding(padding: EdgeInsets.all(14), child: Text('No payments yet'))
                  : Column(children: [
                      for (var i = 0; i < pays.length; i++) ...[
                        if (i > 0) const Divider(),
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          leading: const Icon(Icons.receipt_long_rounded, color: GX.mint),
                          title: Text('${maskMoney(context, pays[i].amount)} · ${pays[i].mode}',
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                          subtitle: Text('Receipt #${pays[i].receiptNo} · ${fmtDay(pays[i].date)}',
                              style: TextStyle(fontSize: 11, color: pal.muted)),
                          trailing: IconButton(
                              tooltip: 'PDF receipt',
                              icon: Icon(Icons.picture_as_pdf_rounded, color: pal.muted),
                              onPressed: () => ReceiptService.share(app, pays[i])),
                          onLongPress: () async {
                            if (await confirm(context, 'Delete payment?', 'Receipt ${pays[i].receiptNo} will be removed.',
                                ok: 'Delete', danger: true)) {
                              await app.deletePayment(pays[i].id!);
                            }
                          },
                        ),
                      ]
                    ]),
            ),
            SectionTitle('Body progress',
                trailing: TextButton.icon(
                    onPressed: () => showBodySheet(context, m),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Add'))),
            GxCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: body.isEmpty
                  ? const Padding(padding: EdgeInsets.all(14), child: Text('No measurements yet'))
                  : Column(children: [
                      for (final b in body.reversed)
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.monitor_weight_rounded, color: GX.sky),
                          title: Text(
                              '${b.weightKg.toStringAsFixed(1)} kg${b.bmiValue == null ? '' : ' · BMI ${b.bmiValue!.toStringAsFixed(1)}'}${b.bodyFat == null ? '' : ' · ${b.bodyFat!.toStringAsFixed(1)}% fat'}'),
                          subtitle: Text('${fmtDay(b.date)}${b.note.isEmpty ? '' : ' · ${b.note}'}'),
                          trailing: IconButton(
                              icon: const Icon(Icons.delete_outline_rounded, size: 20),
                              onPressed: () => app.deleteBody(b.id!)),
                        ),
                    ]),
            ),
            SectionTitle('Details'),
            GxCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _kv(context, 'Mobile', m.phone),
                if (m.altPhone.isNotEmpty) _kv(context, 'Alt. phone', m.altPhone),
                if (m.email.isNotEmpty) _kv(context, 'Email', m.email),
                if (m.gender.isNotEmpty) _kv(context, 'Gender', m.gender),
                if (m.dob != null) _kv(context, 'Date of birth', fmtDay(m.dob!)),
                if (m.address.isNotEmpty) _kv(context, 'Address', m.address),
                _kv(context, 'Location', app.locationById(m.locationId)?.name ?? '-'),
                if (m.emergencyName.isNotEmpty || m.emergencyPhone.isNotEmpty)
                  _kv(context, 'Emergency', '${m.emergencyName} ${m.emergencyPhone}'),
                if (m.healthNotes.isNotEmpty) _kv(context, 'Health notes', m.healthNotes),
              ]),
            ),
          ]),
        ),
      ]),
    );
  }

  Widget _kv(BuildContext c, String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 110, child: Text(k, style: TextStyle(color: c.pal.muted, fontSize: 13))),
          Expanded(child: Text(v, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500))),
        ]),
      );

  Widget _planCard(BuildContext context, AppState app, MemberView v) {
    final pal = context.pal;
    final cur = v.current;
    final m = v.member;
    if (cur == null) {
      return GxCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('No active plan', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
          const SizedBox(height: 8),
          SizedBox(
              width: double.infinity,
              child: FilledButton(
                  onPressed: () => showPlanSheet(context, m, mode: PlanSheetMode.renew),
                  child: const Text('Start a plan'))),
        ]),
      );
    }
    final total = (cur.endDate - cur.startDate).clamp(1, 100000);
    final usedFrac = (todayEpoch() - cur.startDate) / total;
    final frozen = cur.status == subFrozen;
    final grad = switch (v.status) {
      MemberStatus.overdue => GX.gCoral,
      MemberStatus.expiring => GX.gPeach,
      MemberStatus.frozen => GX.gSky,
      _ => GX.gMint,
    };
    return GxCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text('${cur.planName} plan', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14))),
          Text(maskMoney(context, cur.payableAmount), style: TextStyle(fontSize: 12, color: pal.muted)),
        ]),
        const SizedBox(height: 3),
        Text(
            '${fmtDayShort(cur.startDate)} → ${fmtDay(cur.endDate)} · ${v.balance > 0 ? 'Due ${maskMoney(context, v.balance)}' : 'Paid in full'}${frozen ? ' · frozen ${fmtDayShort(cur.frozenOn!)}' : ''}',
            style: TextStyle(fontSize: 11.5, color: v.balance > 0 ? GX.coral : pal.muted, fontWeight: FontWeight.w500)),
        const SizedBox(height: 8),
        ProgressBar(value: usedFrac, gradient: grad),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
              child: FilledButton(
                  onPressed: () => showPlanSheet(context, m, mode: PlanSheetMode.renew), child: const Text('Renew'))),
          const SizedBox(width: 6),
          Expanded(
              child: OutlinedButton(
                  onPressed: () async {
                    if (frozen) {
                      await app.unfreeze(cur);
                      if (context.mounted) snack(context, 'Unfrozen · end date extended to ${fmtDay(cur.endDate)}');
                    } else if (await confirm(context, 'Freeze membership?',
                        'Days while frozen are added back to the end date when you unfreeze.', ok: 'Freeze')) {
                      await app.freeze(cur);
                    }
                  },
                  child: Text(frozen ? 'Unfreeze' : 'Freeze'))),
          const SizedBox(width: 6),
          Expanded(
              child: OutlinedButton(
                  onPressed: () => showPlanSheet(context, m, mode: PlanSheetMode.upgrade), child: const Text('Upgrade'))),
          const SizedBox(width: 6),
          Expanded(
              child: OutlinedButton(onPressed: () => showPaymentSheet(context, m, cur), child: const Text('Pay'))),
        ]),
      ]),
    );
  }

  Future<void> _menu(BuildContext context, AppState app, MemberView v, String s) async {
    final m = v.member;
    switch (s) {
      case 'move':
        final others = app.locations.where((l) => l.id != m.locationId).toList();
        if (others.isEmpty) {
          snack(context, 'Add another location first (More → Locations).');
          return;
        }
        final loc = await showDialog<Location>(
          context: context,
          builder: (c) => SimpleDialog(title: const Text('Move to'), children: [
            for (final l in others) SimpleDialogOption(onPressed: () => Navigator.pop(c, l), child: Text(l.name)),
          ]),
        );
        if (loc != null) {
          await app.moveMember(m, loc.id!);
          if (context.mounted) snack(context, 'Moved to ${loc.name}');
        }
      case 'active':
        await app.setMemberActive(m, !m.active);
      case 'delete':
        if (await confirm(context, 'Delete ${m.name}?',
            'This permanently deletes the member with all plans, payments and attendance.',
            ok: 'Delete', danger: true)) {
          await app.deleteMember(m.id!);
          if (context.mounted) Navigator.pop(context);
        }
    }
  }
}

enum PlanSheetMode { renew, upgrade }

/// Renew / upgrade sheet with editable start date.
Future<void> showPlanSheet(BuildContext context, Member m, {required PlanSheetMode mode}) async {
  final app = context.read<AppState>();
  final plans = app.plansFor(m.locationId);
  if (plans.isEmpty) {
    snack(context, 'No plans for this location. Add one in More → Plans.', error: true);
    return;
  }
  final cur = app.view(m.id!)?.current;
  Plan plan = plans.firstWhere((p) => p.id == cur?.planId, orElse: () => plans.first);
  int start = mode == PlanSheetMode.upgrade ? todayEpoch() : renewalStart(cur?.endDate, todayEpoch());
  final amount = TextEditingController(text: plan.price.toStringAsFixed(0));
  final discount = TextEditingController(text: '0');
  final paid = TextEditingController(text: plan.price.toStringAsFixed(0));
  String payMode = 'Cash';
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (c) => StatefulBuilder(builder: (c, set) {
      return Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.of(c).viewInsets.bottom + 16),
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Text(mode == PlanSheetMode.renew ? 'Renew membership' : 'Upgrade plan',
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
            if (mode == PlanSheetMode.upgrade)
              Text('The current plan ends today and the new plan starts.',
                  style: TextStyle(color: c.pal.muted, fontSize: 12)),
            const SizedBox(height: 12),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final p in plans)
                ChoiceChip(
                  label: Text('${p.name} · ${app.money(p.price)}',
                      style: TextStyle(
                          color: p.id == plan.id ? Theme.of(c).colorScheme.onPrimary : c.pal.ink,
                          fontWeight: FontWeight.w600)),
                  selected: p.id == plan.id,
                  onSelected: (_) => set(() {
                    plan = p;
                    amount.text = p.price.toStringAsFixed(0);
                    paid.text = p.price.toStringAsFixed(0);
                  }),
                ),
            ]),
            const SizedBox(height: 12),
            DateField(
                label: 'Plan start date',
                value: start,
                onChanged: (d) => set(() => start = d ?? start),
                firstDate: DateTime(2000)),
            Padding(
              padding: const EdgeInsets.only(top: 4, left: 4),
              child: Text('Ends ${fmtDay(planEnd(start, plan.durationDays))}',
                  style: TextStyle(fontSize: 12, color: c.pal.muted)),
            ),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                  child: TextField(
                      controller: amount,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Amount'))),
              const SizedBox(width: 8),
              Expanded(
                  child: TextField(
                      controller: discount,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Discount'))),
            ]),
            const SizedBox(height: 10),
            TextField(
                controller: paid,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Paid now')),
            const SizedBox(height: 8),
            Wrap(spacing: 6, children: [
              for (final pm in paymentModes)
                ChoiceChip(
                    label: Text(pm,
                        style: TextStyle(
                            color: pm == payMode ? Theme.of(c).colorScheme.onPrimary : c.pal.ink,
                            fontWeight: FontWeight.w600)),
                    selected: pm == payMode,
                    onSelected: (_) => set(() => payMode = pm)),
            ]),
            const SizedBox(height: 14),
            SizedBox(
              height: 48,
              child: FilledButton(
                onPressed: () async {
                  await app.startSubscription(
                    member: m,
                    plan: plan,
                    startDate: start,
                    amount: double.tryParse(amount.text) ?? plan.price,
                    discount: double.tryParse(discount.text) ?? 0,
                    paidNow: double.tryParse(paid.text) ?? 0,
                    mode: payMode,
                    endCurrent: mode == PlanSheetMode.upgrade,
                  );
                  if (c.mounted) Navigator.pop(c);
                  if (context.mounted) snack(context, '${plan.name} plan saved');
                },
                child: Text(mode == PlanSheetMode.renew ? 'Save renewal' : 'Save upgrade'),
              ),
            ),
          ]),
        ),
      );
    }),
  );
}

Future<void> showPaymentSheet(BuildContext context, Member m, Subscription? sub) async {
  final app = context.read<AppState>();
  final balance = sub == null ? 0.0 : balanceOf(sub.lite, app.paidFor(sub.id!));
  final amount = TextEditingController(text: balance > 0 ? balance.toStringAsFixed(0) : '');
  final note = TextEditingController();
  String mode = 'Cash';
  int date = todayEpoch();
  String? err;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (c) => StatefulBuilder(builder: (c, set) {
      return Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.of(c).viewInsets.bottom + 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          const Text('Record payment', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
          Text(sub == null ? 'Not linked to a plan' : '${sub.planName} · balance ${app.money(balance)}',
              style: TextStyle(color: c.pal.muted, fontSize: 12)),
          const SizedBox(height: 12),
          TextField(
              controller: amount,
              autofocus: true,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: 'Amount *', errorText: err)),
          const SizedBox(height: 10),
          DateField(label: 'Payment date', value: date, onChanged: (d) => set(() => date = d ?? date)),
          const SizedBox(height: 8),
          Wrap(spacing: 6, children: [
            for (final pm in paymentModes)
              ChoiceChip(
                  label: Text(pm,
                      style: TextStyle(
                          color: pm == mode ? Theme.of(c).colorScheme.onPrimary : c.pal.ink, fontWeight: FontWeight.w600)),
                  selected: pm == mode,
                  onSelected: (_) => set(() => mode = pm)),
          ]),
          const SizedBox(height: 8),
          TextField(controller: note, decoration: const InputDecoration(labelText: 'Note')),
          const SizedBox(height: 14),
          SizedBox(
            height: 48,
            child: FilledButton(
              onPressed: () async {
                final a = double.tryParse(amount.text.trim());
                if (a == null || a <= 0) {
                  set(() => err = 'Enter an amount');
                  return;
                }
                final pay = await app.addPayment(member: m, sub: sub, amount: a, date: date, mode: mode, note: note.text.trim());
                if (c.mounted) Navigator.pop(c);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text('Saved receipt ${pay.receiptNo}'),
                    action: SnackBarAction(label: 'PDF', onPressed: () => ReceiptService.share(app, pay)),
                  ));
                }
              },
              child: const Text('Save payment'),
            ),
          ),
        ]),
      );
    }),
  );
}

Future<void> showBodySheet(BuildContext context, Member m) async {
  final app = context.read<AppState>();
  final prev = app.bodyOf(m.id!);
  final w = TextEditingController();
  final h = TextEditingController(text: prev.isEmpty ? '' : (prev.last.heightCm?.toStringAsFixed(0) ?? ''));
  final f = TextEditingController();
  final n = TextEditingController();
  int date = todayEpoch();
  String? err;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.of(c).viewInsets.bottom + 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          const Text('Body measurement', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
                child: TextField(
                    controller: w,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(labelText: 'Weight (kg) *', errorText: err))),
            const SizedBox(width: 8),
            Expanded(
                child: TextField(
                    controller: h,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Height (cm)'))),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
                child: TextField(
                    controller: f,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Body fat % (optional)'))),
            const SizedBox(width: 8),
            Expanded(child: DateField(label: 'Date', value: date, onChanged: (d) => set(() => date = d ?? date))),
          ]),
          const SizedBox(height: 10),
          TextField(controller: n, decoration: const InputDecoration(labelText: 'Note')),
          const SizedBox(height: 14),
          SizedBox(
            height: 48,
            child: FilledButton(
              onPressed: () async {
                final wv = double.tryParse(w.text.trim());
                if (wv == null || wv <= 0) {
                  set(() => err = 'Enter weight');
                  return;
                }
                await app.addBody(BodyProgress(
                    memberId: m.id!,
                    date: date,
                    weightKg: wv,
                    heightCm: double.tryParse(h.text.trim()),
                    bodyFat: double.tryParse(f.text.trim()),
                    note: n.text.trim()));
                if (c.mounted) Navigator.pop(c);
              },
              child: const Text('Save measurement'),
            ),
          ),
        ]),
      ),
    ),
  );
}
