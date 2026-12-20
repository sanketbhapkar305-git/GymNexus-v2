import 'dart:io';

// Business profile, Locations, Plans, Trainers & PT, Body progress list.
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/models.dart';
import '../../data/repository.dart';
import '../../logic/calc.dart';
import '../format.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'member_profile.dart';

// ------------------------------------------------------------------ business profile
class BusinessProfileScreen extends StatefulWidget {
  const BusinessProfileScreen({super.key, this.onboarding = false, this.onSaved});
  final bool onboarding;
  final VoidCallback? onSaved;
  @override
  State<BusinessProfileScreen> createState() => _BusinessProfileScreenState();
}

class _BusinessProfileScreenState extends State<BusinessProfileScreen> {
  final _name = TextEditingController();
  final _owner = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _currency = TextEditingController(text: '₹');
  String? _logo;
  String? _nameErr;
  String? _phoneErr;

  @override
  void initState() {
    super.initState();
    final p = context.read<AppState>().profile;
    if (p != null) {
      _name.text = p.name;
      _owner.text = p.ownerName;
      _phone.text = p.phone;
      _email.text = p.email;
      _currency.text = p.currency;
      _logo = p.logoPath;
    }
  }

  Future<void> _pickLogo() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 800, imageQuality: 85);
    if (x == null || !mounted) return;
    final stored = await context.read<AppState>().storeImage(x.path, 'logo');
    setState(() => _logo = stored);
  }

  Future<void> _save() async {
    setState(() {
      _nameErr = _name.text.trim().isEmpty ? 'Gym name is required' : null;
      _phoneErr = _phone.text.trim().isNotEmpty && !isValidMobile(_phone.text) ? 'Enter a 10-digit mobile number' : null;
    });
    if (_nameErr != null || _phoneErr != null) {
      snack(context, _nameErr ?? _phoneErr!, error: true);
      return;
    }
    final app = context.read<AppState>();
    final p = app.profile ?? BusinessProfile();
    p
      ..name = _name.text.trim()
      ..ownerName = _owner.text.trim()
      ..phone = normalizePhone(_phone.text)
      ..email = _email.text.trim()
      ..currency = _currency.text.trim().isEmpty ? '₹' : _currency.text.trim()
      ..logoPath = _logo;
    await app.saveProfile(p);
    if (!mounted) return;
    if (widget.onSaved != null) {
      widget.onSaved!();
    } else {
      snack(context, 'Business profile saved');
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          automaticallyImplyLeading: !widget.onboarding,
          title: Text(widget.onboarding ? 'Set up your gym' : 'Business profile')),
      bottomNavigationBar: SaveBar(label: widget.onboarding ? 'Continue' : 'Save', onPressed: _save),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        if (widget.onboarding)
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: Text('Step 1 of 2 · Tell us about your business. You can change this later in More → Business profile.'),
          ),
        Center(
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: _pickLogo,
            child: Column(children: [
              _logo == null
                  ? Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(color: context.pal.primaryS, borderRadius: BorderRadius.circular(22)),
                      child: Icon(Icons.add_photo_alternate_rounded, color: context.pal.primary, size: 34))
                  : ClipRRect(
                      borderRadius: BorderRadius.circular(22),
                      child: Image.file(File(_logo!), width: 80, height: 80, fit: BoxFit.cover)),
              const SizedBox(height: 6),
              Text(_logo == null ? 'Add gym logo' : 'Change logo', style: TextStyle(color: context.pal.muted, fontSize: 12)),
            ]),
          ),
        ),
        const SizedBox(height: 16),
        TextField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(labelText: 'Gym / business name *', errorText: _nameErr)),
        const SizedBox(height: 12),
        TextField(
            controller: _owner,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Owner name')),
        const SizedBox(height: 12),
        TextField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(labelText: 'Phone', errorText: _phoneErr)),
        const SizedBox(height: 12),
        TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'Email')),
        const SizedBox(height: 12),
        TextField(controller: _currency, decoration: const InputDecoration(labelText: 'Currency symbol')),
      ]),
    );
  }
}

// ------------------------------------------------------------------ locations
class LocationsScreen extends StatelessWidget {
  const LocationsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(title: const Text('Locations')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showLocationSheet(context, null),
        icon: const Icon(Icons.add_location_alt_rounded),
        label: const Text('Add location', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(14, 12, 14, 96), children: [
        for (final l in app.locations) ...[
          GxCard(
            onTap: () => showLocationSheet(context, l),
            child: Row(children: [
              softIcon(context, Icons.location_on_rounded, Soft.lav(context)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(l.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text(
                      '${app.members.where((m) => m.locationId == l.id).length} members'
                      '${l.address.isEmpty ? '' : ' · ${l.address}'}',
                      style: TextStyle(fontSize: 12, color: context.pal.muted)),
                ]),
              ),
              if (l.id == app.locationId) const Pill('Current', bg: GX.mintS, fg: Color(0xFF1E6A4B)),
            ]),
          ),
          const SizedBox(height: 8),
        ],
      ]),
    );
  }
}

class LocationForm extends StatefulWidget {
  const LocationForm({super.key, this.existing, this.onSaved, this.saveLabel = 'Save location'});
  final Location? existing;
  final ValueChanged<int>? onSaved;
  final String saveLabel;
  @override
  State<LocationForm> createState() => _LocationFormState();
}

class _LocationFormState extends State<LocationForm> {
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _addr = TextEditingController(text: widget.existing?.address ?? '');
  late final _phone = TextEditingController(text: widget.existing?.phone ?? '');
  String? _err;

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      setState(() => _err = 'Location name is required');
      snack(context, 'Location name is required', error: true);
      return;
    }
    final app = context.read<AppState>();
    final l = widget.existing ?? Location(name: '');
    l
      ..name = _name.text.trim()
      ..address = _addr.text.trim()
      ..phone = _phone.text.trim();
    final id = await app.saveLocation(l);
    widget.onSaved?.call(id);
  }

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(labelText: 'Location / branch name *', hintText: 'e.g. Baner, Pune', errorText: _err)),
        const SizedBox(height: 12),
        TextField(controller: _addr, decoration: const InputDecoration(labelText: 'Address')),
        const SizedBox(height: 12),
        TextField(
            controller: _phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone')),
        const SizedBox(height: 8),
        if (widget.existing == null)
          Text('4 default plans (Monthly, Quarterly, Half-yearly, Yearly) will be created. Edit them in More → Plans.',
              style: TextStyle(fontSize: 12, color: context.pal.muted)),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          height: 48,
          child: FilledButton(onPressed: _save, child: Text(widget.saveLabel)),
        ),
      ]);
}

Future<void> showLocationSheet(BuildContext context, Location? l) async {
  final app = context.read<AppState>();
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (c) => Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.of(c).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(l == null ? 'New location' : 'Edit location', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
          const SizedBox(height: 12),
          LocationForm(existing: l, onSaved: (_) => Navigator.pop(c)),
          if (l != null)
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: GX.coral),
              onPressed: () async {
                final ok = await confirm(c, 'Delete location?', 'Only locations without members can be deleted.',
                    ok: 'Delete', danger: true);
                if (!ok) return;
                final done = await app.deleteLocation(l.id!);
                if (c.mounted) {
                  Navigator.pop(c);
                  if (!done) snack(context, 'Cannot delete: location has members or is the only one', error: true);
                }
              },
              icon: const Icon(Icons.delete_outline_rounded),
              label: const Text('Delete location'),
            ),
        ]),
      ),
    ),
  );
}

// ------------------------------------------------------------------ plans
class PlansScreen extends StatelessWidget {
  const PlansScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final plans = app.plansFor(app.locationId, includeArchived: true);
    return Scaffold(
      appBar: AppBar(title: const ScopedTitle('Plans')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _planSheet(context, null),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add plan', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(14, 12, 14, 96), children: [
        for (final p in plans) ...[
          GxCard(
            onTap: () => _planSheet(context, p),
            child: Row(children: [
              softIcon(context, Icons.card_membership_rounded, p.archived ? Soft.butter(context) : Soft.lav(context)),
              const SizedBox(width: 10),
              Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text('${p.durationDays} days${p.archived ? ' · archived' : ''}',
                    style: TextStyle(fontSize: 12, color: context.pal.muted)),
              ])),
              Text(app.money(p.price), style: const TextStyle(fontWeight: FontWeight.w700)),
            ]),
          ),
          const SizedBox(height: 8),
        ],
      ]),
    );
  }

  Future<void> _planSheet(BuildContext context, Plan? p) async {
    final app = context.read<AppState>();
    final name = TextEditingController(text: p?.name ?? '');
    final days = TextEditingController(text: p == null ? '30' : '${p.durationDays}');
    final price = TextEditingController(text: p == null ? '' : p.price.toStringAsFixed(0));
    var archived = p?.archived ?? false;
    String? err;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.of(c).viewInsets.bottom),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(p == null ? 'New plan' : 'Edit plan', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
            const SizedBox(height: 12),
            TextField(controller: name, decoration: InputDecoration(labelText: 'Plan name *', errorText: err)),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                  child: TextField(
                      controller: days,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Duration (days)'))),
              const SizedBox(width: 10),
              Expanded(
                  child: TextField(
                      controller: price,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(labelText: 'Price (${app.profile?.currency ?? '₹'})'))),
            ]),
            if (p != null)
              SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Archived (hidden when adding members)'),
                  value: archived,
                  onChanged: (v) => set(() => archived = v)),
            const SizedBox(height: 12),
            SizedBox(
              height: 48,
              child: FilledButton(
                onPressed: () async {
                  final d = int.tryParse(days.text.trim()) ?? 0;
                  if (name.text.trim().isEmpty || d <= 0) {
                    set(() => err = name.text.trim().isEmpty ? 'Plan name is required' : null);
                    snack(c, d <= 0 ? 'Duration must be at least 1 day' : 'Plan name is required', error: true);
                    return;
                  }
                  final plan = p ?? Plan(locationId: app.locationId, name: '', durationDays: 30, price: 0);
                  plan
                    ..name = name.text.trim()
                    ..durationDays = d
                    ..price = double.tryParse(price.text.trim()) ?? 0
                    ..archived = archived;
                  await app.savePlan(plan);
                  if (c.mounted) Navigator.pop(c);
                },
                child: const Text('Save plan'),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ trainers & PT
class TrainersScreen extends StatelessWidget {
  const TrainersScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final trainers = app.trainers.where((t) => t.locationId == app.locationId).toList();
    final ptList = app.pts.where((p) => trainers.any((t) => t.id == p.trainerId)).toList()
      ..sort((a, b) => b.startDate.compareTo(a.startDate));
    return Scaffold(
      appBar: AppBar(title: const ScopedTitle('Trainers & PT')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _trainerSheet(context, null),
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('Add trainer', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(14, 12, 14, 96), children: [
        const SectionTitle('Trainers'),
        if (trainers.isEmpty) const EmptyState(icon: Icons.sports_gymnastics_rounded, text: 'No trainers yet.'),
        for (final t in trainers) ...[
          GxCard(
            onTap: () => _trainerSheet(context, t),
            child: Row(children: [
              Avatar(name: t.name),
              const SizedBox(width: 10),
              Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text([t.specialty, t.phone].where((e) => e.isNotEmpty).join(' · '),
                    style: TextStyle(fontSize: 12, color: context.pal.muted)),
              ])),
              Text('${app.pts.where((p) => p.trainerId == t.id).length} PT', style: TextStyle(color: context.pal.muted)),
            ]),
          ),
          const SizedBox(height: 8),
        ],
        SectionTitle('PT packages',
            trailing: trainers.isEmpty
                ? null
                : TextButton.icon(
                    onPressed: () => _ptSheet(context, trainers, null),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('New package'))),
        if (ptList.isEmpty) const EmptyState(icon: Icons.fitness_center_rounded, text: 'No PT packages yet.'),
        for (final p in ptList) ...[
          GxCard(
            onTap: () => _ptSheet(context, trainers, p),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                    child: Text(app.memberById(p.memberId)?.name ?? 'Member',
                        style: const TextStyle(fontWeight: FontWeight.w700))),
                Text('${p.sessionsUsed}/${p.sessionsTotal} sessions', style: const TextStyle(fontWeight: FontWeight.w600)),
              ]),
              Text(
                  'with ${trainers.where((t) => t.id == p.trainerId).firstOrNull?.name ?? '-'} · ${app.money(p.price)} · '
                  '${fmtDayShort(p.startDate)} → ${fmtDay(p.endDate)}',
                  style: TextStyle(fontSize: 12, color: context.pal.muted)),
              const SizedBox(height: 8),
              ProgressBar(value: p.sessionsTotal == 0 ? 0 : p.sessionsUsed / p.sessionsTotal, gradient: GX.gLav),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: p.sessionsUsed >= p.sessionsTotal
                      ? null
                      : () {
                          p.sessionsUsed++;
                          app.savePt(p);
                        },
                  icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
                  label: const Text('Mark session used'),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 8),
        ],
      ]),
    );
  }

  Future<void> _trainerSheet(BuildContext context, Trainer? t) async {
    final app = context.read<AppState>();
    final name = TextEditingController(text: t?.name ?? '');
    final phone = TextEditingController(text: t?.phone ?? '');
    final spec = TextEditingController(text: t?.specialty ?? '');
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (c) => Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.of(c).viewInsets.bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(t == null ? 'New trainer' : 'Edit trainer', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
          const SizedBox(height: 12),
          TextField(controller: name, decoration: const InputDecoration(labelText: 'Name *')),
          const SizedBox(height: 12),
          TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone')),
          const SizedBox(height: 12),
          TextField(controller: spec, decoration: const InputDecoration(labelText: 'Specialty (e.g. Strength, Yoga)')),
          const SizedBox(height: 12),
          SizedBox(
            height: 48,
            child: FilledButton(
              onPressed: () async {
                if (name.text.trim().isEmpty) {
                  snack(c, 'Trainer name is required', error: true);
                  return;
                }
                final tr = t ?? Trainer(locationId: app.locationId, name: '');
                tr
                  ..name = name.text.trim()
                  ..phone = phone.text.trim()
                  ..specialty = spec.text.trim();
                await app.saveTrainer(tr);
                if (c.mounted) Navigator.pop(c);
              },
              child: const Text('Save trainer'),
            ),
          ),
          if (t != null)
            TextButton(
                style: TextButton.styleFrom(foregroundColor: GX.coral),
                onPressed: () async {
                  await app.deleteTrainer(t.id!);
                  if (c.mounted) Navigator.pop(c);
                },
                child: const Text('Delete trainer')),
        ]),
      ),
    );
  }

  Future<void> _ptSheet(BuildContext context, List<Trainer> trainers, PtPackage? p) async {
    final app = context.read<AppState>();
    final members = app.viewsFor(app.locationId).map((v) => v.member).toList();
    if (members.isEmpty) {
      snack(context, 'Add members first', error: true);
      return;
    }
    int memberId = p?.memberId ?? members.first.id!;
    int trainerId = p?.trainerId ?? trainers.first.id!;
    final sessions = TextEditingController(text: '${p?.sessionsTotal ?? 12}');
    final price = TextEditingController(text: p == null ? '' : p.price.toStringAsFixed(0));
    int start = p?.startDate ?? todayEpoch();
    int end = p?.endDate ?? todayEpoch() + 30;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.of(c).viewInsets.bottom),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text('PT package', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                initialValue: memberId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Member'),
                items: [for (final m in members) DropdownMenuItem(value: m.id, child: Text('${m.name} · ${m.memberCode}'))],
                onChanged: (v) => set(() => memberId = v ?? memberId),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                initialValue: trainerId,
                decoration: const InputDecoration(labelText: 'Trainer'),
                items: [for (final t in trainers) DropdownMenuItem(value: t.id, child: Text(t.name))],
                onChanged: (v) => set(() => trainerId = v ?? trainerId),
              ),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                    child: TextField(
                        controller: sessions,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Sessions'))),
                const SizedBox(width: 10),
                Expanded(
                    child: TextField(
                        controller: price, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Price'))),
              ]),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: DateField(label: 'Start', value: start, onChanged: (v) => set(() => start = v ?? start))),
                const SizedBox(width: 10),
                Expanded(child: DateField(label: 'End', value: end, onChanged: (v) => set(() => end = v ?? end))),
              ]),
              const SizedBox(height: 12),
              SizedBox(
                height: 48,
                child: FilledButton(
                  onPressed: () async {
                    final pkg = p ??
                        PtPackage(memberId: memberId, trainerId: trainerId, sessionsTotal: 0, price: 0, startDate: start, endDate: end);
                    pkg
                      ..memberId = memberId
                      ..trainerId = trainerId
                      ..sessionsTotal = int.tryParse(sessions.text.trim()) ?? 0
                      ..price = double.tryParse(price.text.trim()) ?? 0
                      ..startDate = start
                      ..endDate = end;
                    await app.savePt(pkg);
                    if (c.mounted) Navigator.pop(c);
                  },
                  child: const Text('Save package'),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ body progress list
class BodyProgressListScreen extends StatelessWidget {
  const BodyProgressListScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final views = app.viewsFor(app.locationId).where((v) => app.bodyOf(v.member.id!).isNotEmpty).toList();
    return Scaffold(
      appBar: AppBar(title: const ScopedTitle('Body progress')),
      body: ListView(padding: const EdgeInsets.fromLTRB(14, 12, 14, 24), children: [
        Text('Add entries from a member\'s profile (Body progress → Add).',
            style: TextStyle(fontSize: 12, color: context.pal.muted)),
        const SizedBox(height: 10),
        if (views.isEmpty) const EmptyState(icon: Icons.monitor_weight_rounded, text: 'No body progress recorded yet.'),
        for (final v in views) ...[
          Builder(builder: (context) {
            final list = app.bodyOf(v.member.id!);
            final first = list.first, last = list.last;
            final diff = last.weightKg - first.weightKg;
            final b = last.bmiValue;
            return GxCard(
              onTap: () => Navigator.push(
                  context, MaterialPageRoute(builder: (_) => MemberProfileScreen(memberId: v.member.id!))),
              child: Row(children: [
                Avatar(name: v.member.name, photoPath: v.member.photoPath),
                const SizedBox(width: 10),
                Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(v.member.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text('${last.weightKg.toStringAsFixed(1)} kg${b == null ? '' : ' · BMI ${b.toStringAsFixed(1)}'} · ${fmtDay(last.date)}',
                      style: TextStyle(fontSize: 12, color: context.pal.muted)),
                ])),
                if (list.length > 1)
                  Text('${diff <= 0 ? '▼' : '▲'} ${diff.abs().toStringAsFixed(1)} kg',
                      style: TextStyle(fontWeight: FontWeight.w700, color: diff <= 0 ? GX.mint : GX.peach)),
              ]),
            );
          }),
          const SizedBox(height: 8),
        ],
      ]),
    );
  }
}
