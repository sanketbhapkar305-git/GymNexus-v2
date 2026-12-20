import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../data/models.dart';
import '../../data/repository.dart';
import '../../logic/calc.dart';
import '../format.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'member_profile.dart';

/// Add / edit member. The Save button is ALWAYS enabled and pinned at the bottom;
/// validation happens on tap (red error text + scroll to the field + SnackBar).
class MemberFormScreen extends StatefulWidget {
  const MemberFormScreen({super.key, this.member, this.prefillName, this.prefillPhone, this.enquiry});
  final Member? member;
  final String? prefillName;
  final String? prefillPhone;
  final Enquiry? enquiry;
  @override
  State<MemberFormScreen> createState() => _MemberFormScreenState();
}

class _MemberFormScreenState extends State<MemberFormScreen> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _alt = TextEditingController();
  final _email = TextEditingController();
  final _address = TextEditingController();
  final _emName = TextEditingController();
  final _emPhone = TextEditingController();
  final _health = TextEditingController();
  final _discount = TextEditingController(text: '0');
  final _paid = TextEditingController();
  final _admission = TextEditingController(text: '500');
  final _amount = TextEditingController();
  final _nameKey = GlobalKey();
  final _phoneKey = GlobalKey();
  final _nameFocus = FocusNode();
  final _phoneFocus = FocusNode();

  String gender = '';
  int? dob;
  late int joinDate;
  String? photoPath;
  String? nameError, phoneError;
  // plan (new member only)
  Plan? plan;
  late int planStart;
  bool startEdited = false;
  bool admissionFee = false;
  String mode = 'Cash';

  bool get isEdit => widget.member != null;

  @override
  void initState() {
    super.initState();
    final m = widget.member;
    joinDate = m?.joinDate ?? todayEpoch();
    planStart = joinDate;
    if (m != null) {
      _name.text = m.name;
      _phone.text = m.phone;
      _alt.text = m.altPhone;
      _email.text = m.email;
      _address.text = m.address;
      _emName.text = m.emergencyName;
      _emPhone.text = m.emergencyPhone;
      _health.text = m.healthNotes;
      gender = m.gender;
      dob = m.dob;
      photoPath = m.photoPath;
    } else {
      _name.text = widget.prefillName ?? widget.enquiry?.name ?? '';
      _phone.text = widget.prefillPhone ?? widget.enquiry?.phone ?? '';
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _phone, _alt, _email, _address, _emName, _emPhone, _health, _discount, _paid, _admission, _amount]) {
      c.dispose();
    }
    _nameFocus.dispose();
    _phoneFocus.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    final src = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
              leading: const Icon(Icons.photo_camera_rounded),
              title: const Text('Camera'),
              onTap: () => Navigator.pop(c, ImageSource.camera)),
          ListTile(
              leading: const Icon(Icons.photo_library_rounded),
              title: const Text('Gallery'),
              onTap: () => Navigator.pop(c, ImageSource.gallery)),
          if (photoPath != null)
            ListTile(
                leading: const Icon(Icons.delete_outline_rounded),
                title: const Text('Remove photo'),
                onTap: () {
                  setState(() => photoPath = null);
                  Navigator.pop(c);
                }),
        ]),
      ),
    );
    if (src == null || !mounted) return;
    try {
      final x = await ImagePicker().pickImage(source: src, maxWidth: 800, imageQuality: 80);
      if (x == null || !mounted) return;
      final stored = await context.read<AppState>().storeImage(x.path, 'member');
      setState(() => photoPath = stored);
    } catch (e) {
      if (mounted) snack(context, 'Could not get photo: $e', error: true);
    }
  }

  void _selectPlan(Plan? p) {
    setState(() {
      plan = p;
      _amount.text = p == null ? '' : p.price.toStringAsFixed(0);
      if (p != null && _paid.text.isEmpty) _paid.text = p.price.toStringAsFixed(0);
    });
  }

  double _num(TextEditingController c) => double.tryParse(c.text.trim()) ?? 0;

  Future<void> _save() async {
    final app = context.read<AppState>();
    setState(() {
      nameError = _name.text.trim().isEmpty ? 'Full name is required' : null;
      phoneError = _phone.text.trim().isEmpty
          ? 'Mobile number is required'
          : (!isValidMobile(_phone.text) ? 'Enter a valid 10-digit mobile number' : null);
    });
    if (nameError != null || phoneError != null) {
      final key = nameError != null ? _nameKey : _phoneKey;
      final focus = nameError != null ? _nameFocus : _phoneFocus;
      final ctx = key.currentContext;
      if (ctx != null) {
        await Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 300), alignment: 0.2);
      }
      focus.requestFocus();
      if (mounted) snack(context, nameError ?? phoneError!, error: true);
      return;
    }
    final m = widget.member ??
        Member(locationId: app.locationId, name: '', phone: '', joinDate: joinDate);
    m
      ..name = _name.text.trim()
      ..phone = normalizePhone(_phone.text)
      ..altPhone = _alt.text.trim()
      ..email = _email.text.trim()
      ..address = _address.text.trim()
      ..gender = gender
      ..dob = dob
      ..joinDate = joinDate
      ..emergencyName = _emName.text.trim()
      ..emergencyPhone = _emPhone.text.trim()
      ..healthNotes = _health.text.trim()
      ..photoPath = photoPath;
    final duplicate = app.members.where((x) => x.id != m.id && normalizePhone(x.phone) == m.phone).firstOrNull;
    if (duplicate != null && !isEdit) {
      final go = await confirm(context, 'Phone already exists',
          '${duplicate.name} (${duplicate.memberCode}) has the same number. Save anyway?', ok: 'Save');
      if (!go) return;
    }
    final id = await app.saveMember(m);
    if (!isEdit && plan != null) {
      await app.startSubscription(
        member: app.memberById(id)!,
        plan: plan!,
        startDate: planStart,
        amount: _amount.text.trim().isEmpty ? plan!.price : _num(_amount),
        discount: _num(_discount),
        admissionFee: admissionFee ? _num(_admission) : 0,
        paidNow: _num(_paid),
        mode: mode,
      );
    }
    if (widget.enquiry != null) {
      widget.enquiry!.status = 'Converted';
      await app.saveEnquiry(widget.enquiry!);
    }
    if (!mounted) return;
    snack(context, isEdit ? 'Member updated' : 'Member added');
    if (isEdit) {
      Navigator.pop(context);
    } else {
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => MemberProfileScreen(memberId: id)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final pal = context.pal;
    final plans = app.plansFor(widget.member?.locationId ?? app.locationId);
    const gap = SizedBox(height: 10);
    final payable = (plan == null)
        ? 0.0
        : (_amount.text.trim().isEmpty ? plan!.price : _num(_amount)) -
            _num(_discount) +
            (admissionFee ? _num(_admission) : 0);
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(icon: const Icon(Icons.close_rounded), onPressed: () => Navigator.pop(context)),
        title: Text(isEdit ? 'Edit member' : 'New member'),
      ),
      bottomNavigationBar: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: SaveBar(label: isEdit ? 'Save changes' : 'Save member', onPressed: _save),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
        children: [
          Row(children: [
            InkWell(
              customBorder: const CircleBorder(),
              onTap: _pickPhoto,
              child: photoPath != null
                  ? Avatar(name: _name.text, photoPath: photoPath, size: 62)
                  : Container(
                      width: 62,
                      height: 62,
                      decoration: BoxDecoration(color: pal.primaryS, shape: BoxShape.circle),
                      child: Icon(Icons.add_a_photo_rounded, size: 28, color: pal.primary),
                    ),
            ),
            const SizedBox(width: 12),
            Text(photoPath == null ? 'Add photo\nCamera or gallery' : 'Change photo',
                style: TextStyle(fontSize: 12, color: pal.muted)),
          ]),
          const SizedBox(height: 14),
          TextField(
            key: _nameKey,
            controller: _name,
            focusNode: _nameFocus,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(labelText: 'Full name *', errorText: nameError),
            onChanged: (_) {
              if (nameError != null) setState(() => nameError = null);
            },
          ),
          gap,
          TextField(
            key: _phoneKey,
            controller: _phone,
            focusNode: _phoneFocus,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(
                labelText: 'Mobile (WhatsApp) *', errorText: phoneError, prefixText: '+91 ', helperText: '10-digit mobile number'),
            onChanged: (_) {
              if (phoneError != null) setState(() => phoneError = null);
            },
          ),
          gap,
          Row(children: [
            Expanded(
              child: DateField(
                label: 'Joining date',
                value: joinDate,
                firstDate: DateTime(2000),
                lastDate: DateTime.now().add(const Duration(days: 365)),
                helpText: 'Select joining date',
                onChanged: (d) => setState(() {
                  joinDate = d ?? todayEpoch();
                  if (!startEdited) planStart = joinDate;
                }),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: DateField(
                label: 'Date of birth',
                value: dob,
                clearable: true,
                firstDate: DateTime(1930),
                lastDate: DateTime.now(),
                helpText: 'Select date of birth',
                onChanged: (d) => setState(() => dob = d),
              ),
            ),
          ]),
          gap,
          Text('Gender', style: TextStyle(fontSize: 12, color: pal.muted, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Wrap(spacing: 6, children: [
            for (final g in ['Male', 'Female', 'Other'])
              ChoiceChip(
                label: Text(g,
                    style: TextStyle(
                        color: gender == g ? Theme.of(context).colorScheme.onPrimary : pal.ink,
                        fontWeight: FontWeight.w600)),
                selected: gender == g,
                onSelected: (s) => setState(() => gender = s ? g : ''),
              ),
          ]),
          if (!isEdit) ...[
            const SectionTitle('Membership plan (optional)'),
            GxCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                DropdownButtonFormField<int?>(
                  initialValue: plan?.id,
                  decoration: const InputDecoration(labelText: 'Plan'),
                  items: [
                    const DropdownMenuItem<int?>(value: null, child: Text('No plan now')),
                    for (final p in plans)
                      DropdownMenuItem<int?>(
                          value: p.id, child: Text('${p.name} · ${p.durationDays}d · ${app.money(p.price)}')),
                  ],
                  onChanged: (id) => _selectPlan(plans.where((p) => p.id == id).firstOrNull),
                ),
                if (plan != null) ...[
                  gap,
                  DateField(
                    label: 'Plan start date',
                    value: planStart,
                    firstDate: DateTime(2000),
                    helpText: 'Select plan start date',
                    onChanged: (d) => setState(() {
                      planStart = d ?? joinDate;
                      startEdited = true;
                    }),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 4, left: 4),
                    child: Text('Ends ${fmtDay(planEnd(planStart, plan!.durationDays))}',
                        style: TextStyle(fontSize: 11.5, color: pal.muted)),
                  ),
                  gap,
                  Row(children: [
                    Expanded(
                        child: TextField(
                            controller: _amount,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: 'Plan amount'),
                            onChanged: (_) => setState(() {}))),
                    const SizedBox(width: 8),
                    Expanded(
                        child: TextField(
                            controller: _discount,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: 'Discount'),
                            onChanged: (_) => setState(() {}))),
                  ]),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: admissionFee,
                    onChanged: (v) => setState(() => admissionFee = v ?? false),
                    title: const Text('Add admission fee', style: TextStyle(fontSize: 14)),
                    secondary: admissionFee
                        ? SizedBox(
                            width: 100,
                            child: TextField(
                                controller: _admission,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(labelText: 'Fee'),
                                onChanged: (_) => setState(() {})))
                        : null,
                  ),
                  Row(children: [
                    Expanded(
                        child: TextField(
                            controller: _paid,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                                labelText: 'Paid now', helperText: 'Payable ${app.money(payable)}'))),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: mode,
                        decoration: const InputDecoration(labelText: 'Mode'),
                        items: [for (final m in paymentModes) DropdownMenuItem(value: m, child: Text(m))],
                        onChanged: (v) => setState(() => mode = v ?? 'Cash'),
                      ),
                    ),
                  ]),
                ],
              ]),
            ),
          ],
          const SectionTitle('Contact'),
          TextField(
              controller: _alt,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Alternate phone')),
          gap,
          TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email')),
          gap,
          TextField(controller: _address, maxLines: 2, decoration: const InputDecoration(labelText: 'Address')),
          const SectionTitle('Emergency contact'),
          Row(children: [
            Expanded(child: TextField(controller: _emName, decoration: const InputDecoration(labelText: 'Name'))),
            const SizedBox(width: 8),
            Expanded(
                child: TextField(
                    controller: _emPhone,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(labelText: 'Phone'))),
          ]),
          const SectionTitle('Health'),
          TextField(
              controller: _health,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Health notes (injuries, conditions, goals)')),
        ],
      ),
    );
  }
}
