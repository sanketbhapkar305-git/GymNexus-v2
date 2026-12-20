import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/models.dart';
import '../../data/repository.dart';
import '../../logic/calc.dart';
import '../format.dart';
import '../theme.dart';
import '../widgets/common.dart';

class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({super.key});
  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  int offset = 0; // months back from current

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final pal = context.pal;
    final from = monthStart(todayEpoch(), offset);
    final to = monthStart(todayEpoch(), offset + 1);
    final loc = app.allLocations ? null : app.locationId;
    final income = app.collected(loc, from, to);
    final list = app.expenses
        .where((e) => (loc == null || e.locationId == loc) && e.date >= from && e.date < to)
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    final spent = list.fold<double>(0, (a, e) => a + e.amount);
    final byCat = <String, double>{for (final c in expenseCategories) c: 0};
    for (final e in list) {
      byCat[e.category] = (byCat[e.category] ?? 0) + e.amount;
    }
    final cats = byCat.entries.where((e) => e.value > 0).toList()..sort((a, b) => b.value.compareTo(a.value));
    final profit = income - spent;
    return Scaffold(
      appBar: AppBar(title: const Text('Expenses & profit'), actions: [
        Padding(padding: const EdgeInsets.only(right: 12), child: LocationSwitcher(allowAll: true)),
      ]),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showExpenseSheet(context, null),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add expense', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(14, 12, 14, 96), children: [
        Row(children: [
          IconButton(onPressed: () => setState(() => offset--), icon: const Icon(Icons.chevron_left_rounded)),
          Expanded(
              child: Text(fmtMonthYear(from),
                  textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
          IconButton(
              onPressed: offset >= 0 ? null : () => setState(() => offset++),
              icon: const Icon(Icons.chevron_right_rounded)),
        ]),
        const SizedBox(height: 6),
        GxCard(
          gradient: profit >= 0 ? GX.gMint : GX.gCoral,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Net profit', style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 12)),
            Text(maskMoney(context, profit),
                style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Row(children: [
              Expanded(
                  child: Text('Income ${maskMoney(context, income)}',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12))),
              Text('Expenses ${maskMoney(context, spent)}',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12)),
            ]),
          ]),
        ),
        const SizedBox(height: 10),
        GxCard(
          child: Row(children: [
            Donut(
              values: cats.map((e) => e.value).toList(),
              center: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('Spent', style: TextStyle(fontSize: 10, color: pal.muted)),
                Text(app.hideRevenue ? '•••' : formatIndianNumber(spent),
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              ]),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: cats.isEmpty
                  ? Text('No expenses this month', style: TextStyle(color: pal.muted))
                  : Column(children: [
                      for (var i = 0; i < cats.length; i++)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(children: [
                            Container(
                                width: 9,
                                height: 9,
                                decoration: BoxDecoration(
                                    color: donutColors[i % donutColors.length],
                                    borderRadius: BorderRadius.circular(3))),
                            const SizedBox(width: 6),
                            Expanded(child: Text(cats[i].key, style: const TextStyle(fontSize: 12))),
                            Text(maskMoney(context, cats[i].value),
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                          ]),
                        ),
                    ]),
            ),
          ]),
        ),
        const SizedBox(height: 10),
        if (list.isEmpty)
          const EmptyState(icon: Icons.account_balance_wallet_rounded, text: 'No expenses recorded for this month.')
        else
          GxCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: Column(children: [
              for (var i = 0; i < list.length; i++) ...[
                if (i > 0) const Divider(),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: softIcon(context, Icons.receipt_rounded, Soft.peach(context)),
                  title: Text(list[i].category, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(
                      '${fmtDay(list[i].date)} · ${list[i].mode}${list[i].note.isEmpty ? '' : ' · ${list[i].note}'}'
                      '${loc == null ? ' · ${app.locationById(list[i].locationId)?.name ?? ''}' : ''}',
                      style: TextStyle(fontSize: 11.5, color: pal.muted)),
                  trailing: Text(maskMoney(context, list[i].amount),
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  onTap: () => showExpenseSheet(context, list[i]),
                ),
              ]
            ]),
          ),
      ]),
    );
  }
}

Future<void> showExpenseSheet(BuildContext context, Expense? existing) async {
  final app = context.read<AppState>();
  var category = existing?.category ?? expenseCategories.first;
  var mode = existing?.mode ?? 'Cash';
  var date = existing?.date ?? todayEpoch();
  var locId = existing?.locationId ?? app.locationId;
  final amount = TextEditingController(text: existing == null ? '' : existing.amount.toStringAsFixed(0));
  final note = TextEditingController(text: existing?.note ?? '');
  String? amountErr;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.of(c).viewInsets.bottom),
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Text(existing == null ? 'Add expense' : 'Edit expense',
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
            const SizedBox(height: 12),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final cat in expenseCategories)
                ChoiceChip(
                  label: Text(cat,
                      style: TextStyle(
                          color: cat == category ? Theme.of(c).colorScheme.onPrimary : c.pal.ink,
                          fontWeight: FontWeight.w600)),
                  selected: cat == category,
                  onSelected: (_) => set(() => category = cat),
                ),
            ]),
            const SizedBox(height: 12),
            TextField(
              controller: amount,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: 'Amount *', errorText: amountErr),
            ),
            const SizedBox(height: 10),
            DateField(label: 'Date', value: date, onChanged: (v) => set(() => date = v ?? date)),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: mode,
              decoration: const InputDecoration(labelText: 'Mode'),
              items: [for (final m in paymentModes) DropdownMenuItem(value: m, child: Text(m))],
              onChanged: (v) => mode = v ?? mode,
            ),
            if (app.locations.length > 1) ...[
              const SizedBox(height: 10),
              DropdownButtonFormField<int>(
                initialValue: locId,
                decoration: const InputDecoration(labelText: 'Location'),
                items: [for (final l in app.locations) DropdownMenuItem(value: l.id, child: Text(l.name))],
                onChanged: (v) => locId = v ?? locId,
              ),
            ],
            const SizedBox(height: 10),
            TextField(controller: note, decoration: const InputDecoration(labelText: 'Note')),
            const SizedBox(height: 14),
            Row(children: [
              if (existing != null)
                IconButton(
                  icon: const Icon(Icons.delete_outline_rounded, color: GX.coral),
                  onPressed: () async {
                    await app.deleteExpense(existing.id!);
                    if (c.mounted) Navigator.pop(c);
                  },
                ),
              Expanded(
                child: FilledButton(
                  onPressed: () async {
                    final a = double.tryParse(amount.text.trim());
                    if (a == null || a <= 0) {
                      set(() => amountErr = 'Enter an amount');
                      return;
                    }
                    await app.saveExpense(Expense(
                        id: existing?.id,
                        locationId: locId,
                        category: category,
                        amount: a,
                        date: date,
                        mode: mode,
                        note: note.text.trim()));
                    if (c.mounted) Navigator.pop(c);
                  },
                  child: const Text('Save expense'),
                ),
              ),
            ]),
          ]),
        ),
      ),
    ),
  );
}
