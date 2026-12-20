import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/models.dart';
import '../../data/repository.dart';
import '../../logic/calc.dart';
import '../../services/share_export.dart';
import '../format.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'member_form.dart';

const _filters = ['All', 'New', 'Follow-up', 'Trial', 'Converted', 'Lost', 'Due today'];

class EnquiriesScreen extends StatefulWidget {
  const EnquiriesScreen({super.key, this.initialFilter});
  final String? initialFilter;
  @override
  State<EnquiriesScreen> createState() => _EnquiriesScreenState();
}

class _EnquiriesScreenState extends State<EnquiriesScreen> {
  late String filter = widget.initialFilter ?? 'All';

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final today = todayEpoch();
    final all = app.enquiries.where((e) => e.locationId == app.locationId).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final ms = monthStart(today);
    final thisMonth = all.where((e) => e.createdAt >= ms).toList();
    final converted = thisMonth.where((e) => e.status == 'Converted').length;
    final pct = thisMonth.isEmpty ? 0 : (converted / thisMonth.length * 100).round();
    bool due(Enquiry e) =>
        e.status != 'Converted' &&
        e.status != 'Lost' &&
        ((e.followUpDate != null && e.followUpDate! <= today) ||
            (e.trialDateTime != null &&
                epochDay(DateTime.fromMillisecondsSinceEpoch(e.trialDateTime!)) == today));
    final list = all.where((e) {
      if (filter == 'All') return true;
      if (filter == 'Due today') return due(e);
      return e.status == filter;
    }).toList();
    return Scaffold(
      appBar: AppBar(title: const ScopedTitle('Enquiries')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showEnquirySheet(context, null),
        icon: const Icon(Icons.person_search_rounded),
        label: const Text('Add enquiry', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 96),
        children: [
          Row(children: [
            Expanded(
                child: StatTile(
                    icon: Icons.person_search_rounded,
                    value: thisMonth.length,
                    label: 'Enquiries this month',
                    gradient: GX.gSky)),
            const SizedBox(width: 9),
            Expanded(
                child: StatTile(
                    icon: Icons.trending_up_rounded, value: pct, label: 'Conversion % ($converted)', gradient: GX.gMint)),
          ]),
          const SizedBox(height: 10),
          SizedBox(
            height: 36,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              for (final f in _filters)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(
                        '$f ${f == 'All' ? all.length : f == 'Due today' ? all.where(due).length : all.where((e) => e.status == f).length}',
                        style: TextStyle(
                            color: f == filter ? Theme.of(context).colorScheme.onPrimary : context.pal.ink,
                            fontWeight: FontWeight.w600)),
                    selected: f == filter,
                    onSelected: (_) => setState(() => filter = f),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 10),
          if (list.isEmpty)
            const EmptyState(icon: Icons.person_search_rounded, text: 'No enquiries here yet.')
          else
            for (final e in list) ...[
              _EnquiryCard(e: e, due: due(e)),
              const SizedBox(height: 8),
            ],
        ],
      ),
    );
  }
}

class _EnquiryCard extends StatelessWidget {
  const _EnquiryCard({required this.e, required this.due});
  final Enquiry e;
  final bool due;
  @override
  Widget build(BuildContext context) {
    final app = context.read<AppState>();
    final pal = context.pal;
    final (bg, fg) = switch (e.status) {
      'Converted' => Soft.mint(context),
      'Lost' => Soft.coral(context),
      'Trial' => Soft.peach(context),
      'Follow-up' => Soft.sky(context),
      _ => Soft.lav(context),
    };
    final details = <String>[
      if (e.interest.isNotEmpty) e.interest,
      e.source,
      if (e.followUpDate != null) 'Follow-up ${fmtDayShort(e.followUpDate!)}',
      if (e.trialDateTime != null) 'Trial ${fmtDateTime(e.trialDateTime!)}',
    ];
    return GxCard(
      onTap: () => showEnquirySheet(context, e),
      leftBorder: due ? GX.peach : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Avatar(name: e.name, size: 36),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(e.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
              Text(details.join(' · '),
                  maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: pal.muted)),
            ]),
          ),
          Pill(e.status, bg: bg, fg: fg),
        ]),
        if (e.status != 'Converted') ...[
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: FilledButton(
                onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => MemberFormScreen(prefillName: e.name, prefillPhone: e.phone, enquiry: e))),
                child: const Text('Convert'),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: GX.whatsapp, foregroundColor: Colors.white),
                onPressed: () => Messaging.whatsapp(e.phone,
                    'Hi ${e.name}, thanks for your interest in ${app.profile?.name ?? 'our gym'}! Would you like to book a free trial session?'),
                icon: const Icon(Icons.chat_rounded, size: 17),
                label: const Text('WhatsApp'),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () async {
                  final d = await showDatePicker(
                      context: context,
                      initialDate: DateTime.now().add(const Duration(days: 1)),
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                      helpText: 'Follow-up date');
                  if (d == null) return;
                  e.followUpDate = epochDay(d);
                  if (e.status == 'New') e.status = 'Follow-up';
                  await app.saveEnquiry(e);
                },
                icon: const Icon(Icons.alarm_rounded, size: 17),
                label: const Text('Remind'),
              ),
            ),
          ]),
        ],
      ]),
    );
  }
}

Future<void> showEnquirySheet(BuildContext context, Enquiry? existing) async {
  final app = context.read<AppState>();
  final e = existing ??
      Enquiry(locationId: app.locationId, name: '', phone: '', followUpDate: todayEpoch() + 1);
  final name = TextEditingController(text: e.name);
  final phone = TextEditingController(text: e.phone);
  final interest = TextEditingController(text: e.interest);
  final notes = TextEditingController(text: e.notes);
  String? nameErr, phoneErr;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (c) => StatefulBuilder(builder: (c, setS) {
      Future<void> save() async {
        nameErr = name.text.trim().isEmpty ? 'Name is required' : null;
        phoneErr = isValidMobile(phone.text) ? null : 'Enter a 10-digit mobile number';
        if (nameErr != null || phoneErr != null) {
          setS(() {});
          return;
        }
        e.name = name.text.trim();
        e.phone = normalizePhone(phone.text);
        e.interest = interest.text.trim();
        e.notes = notes.text.trim();
        await app.saveEnquiry(e);
        if (c.mounted) Navigator.pop(c);
      }

      return Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(existing == null ? 'New enquiry' : 'Edit enquiry',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            TextField(controller: name, decoration: InputDecoration(labelText: 'Name *', errorText: nameErr)),
            const SizedBox(height: 10),
            TextField(
                controller: phone,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(labelText: 'Mobile *', errorText: phoneErr)),
            const SizedBox(height: 10),
            TextField(
                controller: interest,
                decoration: const InputDecoration(labelText: 'Interest (e.g. Weight loss, Quarterly plan)')),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: enquirySources.contains(e.source) ? e.source : 'Other',
              decoration: const InputDecoration(labelText: 'Source'),
              items: [for (final s in enquirySources) DropdownMenuItem(value: s, child: Text(s))],
              onChanged: (v) => e.source = v ?? 'Other',
            ),
            const SizedBox(height: 10),
            Wrap(spacing: 6, children: [
              for (final s in enquiryStatuses)
                ChoiceChip(
                  label: Text(s,
                      style: TextStyle(
                          color: e.status == s ? Theme.of(c).colorScheme.onPrimary : c.pal.ink,
                          fontWeight: FontWeight.w600)),
                  selected: e.status == s,
                  onSelected: (_) => setS(() => e.status = s),
                ),
            ]),
            const SizedBox(height: 10),
            DateField(
                label: 'Follow-up date',
                value: e.followUpDate,
                clearable: true,
                firstDate: DateTime(2020),
                onChanged: (v) => setS(() => e.followUpDate = v)),
            const SizedBox(height: 10),
            InkWell(
              onTap: () async {
                final d = await showDatePicker(
                    context: c,
                    initialDate: DateTime.now(),
                    firstDate: DateTime(2020),
                    lastDate: DateTime.now().add(const Duration(days: 365)),
                    helpText: 'Trial date');
                if (d == null || !c.mounted) return;
                final t = await showTimePicker(context: c, initialTime: const TimeOfDay(hour: 7, minute: 0));
                if (t == null) return;
                setS(() => e.trialDateTime = DateTime(d.year, d.month, d.day, t.hour, t.minute).millisecondsSinceEpoch);
              },
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: 'Trial session',
                  suffixIcon: e.trialDateTime == null
                      ? const Icon(Icons.event_rounded)
                      : IconButton(
                          icon: const Icon(Icons.close_rounded), onPressed: () => setS(() => e.trialDateTime = null)),
                ),
                child: Text(e.trialDateTime == null ? 'Not scheduled' : fmtDateTime(e.trialDateTime!)),
              ),
            ),
            const SizedBox(height: 10),
            TextField(controller: notes, maxLines: 2, decoration: const InputDecoration(labelText: 'Notes')),
            const SizedBox(height: 14),
            SizedBox(height: 48, child: FilledButton(onPressed: save, child: const Text('Save enquiry'))),
            if (existing != null)
              TextButton(
                onPressed: () async {
                  await app.deleteEnquiry(existing.id!);
                  if (c.mounted) Navigator.pop(c);
                },
                child: const Text('Delete', style: TextStyle(color: GX.coral)),
              ),
          ]),
        ),
      );
    }),
  );
}
