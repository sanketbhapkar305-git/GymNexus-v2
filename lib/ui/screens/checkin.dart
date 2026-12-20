import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../../data/models.dart';
import '../../data/repository.dart';
import '../../logic/calc.dart';
import '../format.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'member_profile.dart';

class _Result {
  final MemberView view;
  final bool ok;
  final DateTime at;
  final bool duplicate;
  _Result(this.view, this.ok, this.at, {this.duplicate = false});
}

class CheckinScreen extends StatefulWidget {
  const CheckinScreen({super.key, required this.active});
  final bool active;
  @override
  State<CheckinScreen> createState() => _CheckinScreenState();
}

class _CheckinScreenState extends State<CheckinScreen> {
  MobileScannerController? _ctrl;
  bool _camera = false;
  final List<_Result> _results = [];
  String _q = '';
  String? _lastCode;
  DateTime _lastScanAt = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void didUpdateWidget(covariant CheckinScreen old) {
    super.didUpdateWidget(old);
    if (!widget.active && _camera) _stopCamera();
  }

  @override
  void dispose() {
    _ctrl?.dispose();
    super.dispose();
  }

  void _startCamera() {
    _ctrl ??= MobileScannerController(formats: const [BarcodeFormat.qrCode]);
    setState(() => _camera = true);
  }

  void _stopCamera() {
    _ctrl?.dispose();
    _ctrl = null;
    if (mounted) setState(() => _camera = false);
  }

  void _onDetect(BarcodeCapture cap) {
    for (final b in cap.barcodes) {
      final raw = b.rawValue;
      if (raw == null) continue;
      final now = DateTime.now();
      if (raw == _lastCode && now.difference(_lastScanAt).inSeconds < 4) return;
      _lastCode = raw;
      _lastScanAt = now;
      final parts = raw.split(':');
      if (parts.length >= 2 && parts[0] == 'GNX') {
        final id = int.tryParse(parts[1]);
        final app = context.read<AppState>();
        final m = id == null ? null : app.memberById(id);
        if (m == null) {
          snack(context, 'Member not found on this device', error: true);
        } else {
          _process(m);
        }
      } else {
        snack(context, 'Not a GymNexus membership QR', error: true);
      }
      return;
    }
  }

  Future<void> _process(Member m, {bool force = false}) async {
    final app = context.read<AppState>();
    final v = app.view(m.id!)!;
    final okStatus = v.status == MemberStatus.active || v.status == MemberStatus.expiring;
    if (!okStatus && !force) {
      setState(() => _results.insert(0, _Result(v, false, DateTime.now())));
      return;
    }
    final dup = await app.checkIn(m);
    if (!mounted) return;
    setState(() => _results.insert(0, _Result(app.view(m.id!)!, true, dup ?? DateTime.now(), duplicate: dup != null)));
    if (dup != null) snack(context, '${m.name} already checked in at ${fmtTime(dup)}');
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final pal = context.pal;
    final today = todayEpoch();
    final todays = app.attendanceOn(app.locationId, today);
    final hours = List<double>.filled(17, 0); // 6am..10pm
    for (final a in todays) {
      final h = DateTime.fromMillisecondsSinceEpoch(a.timestamp).hour;
      if (h >= 6 && h <= 22) hours[h - 6]++;
    }
    final ql = _q.trim().toLowerCase();
    final matches = ql.isEmpty
        ? <MemberView>[]
        : app
            .viewsFor(app.locationId)
            .where((v) =>
                v.member.name.toLowerCase().contains(ql) ||
                v.member.memberCode.toLowerCase().contains(ql) ||
                (digitsOnly(ql).isNotEmpty && digitsOnly(v.member.phone).contains(digitsOnly(ql))))
            .take(6)
            .toList();
    return Scaffold(
      appBar: AppBar(
        title: const ScopedTitle('Check-in'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Pill('${todays.length} today', bg: pal.primaryS, fg: pal.primaryD),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Container(
              height: 210,
              decoration: const BoxDecoration(
                gradient: RadialGradient(colors: [Color(0xFF2B3556), GX.navy], center: Alignment(0, -0.1)),
              ),
              child: _camera && _ctrl != null
                  ? Stack(fit: StackFit.expand, children: [
                      MobileScanner(
                        controller: _ctrl,
                        onDetect: _onDetect,
                        errorBuilder: (c, e) => Center(
                            child: Text('Camera unavailable: ${e.errorCode.name}',
                                style: const TextStyle(color: Colors.white))),
                      ),
                      const Center(child: _ScanFrame()),
                      Positioned(
                        right: 8,
                        top: 8,
                        child: IconButton.filledTonal(
                            onPressed: _stopCamera, icon: const Icon(Icons.close_rounded)),
                      ),
                    ])
                  : InkWell(
                      onTap: _startCamera,
                      child: Stack(alignment: Alignment.center, children: [
                        const _ScanFrame(),
                        const Icon(Icons.qr_code_scanner_rounded, color: Colors.white, size: 40),
                        Positioned(
                          bottom: 12,
                          child: Text('Tap to scan the member\'s QR card',
                              style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 12)),
                        ),
                      ]),
                    ),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search_rounded), hintText: 'Or search by name / phone / ID'),
            onChanged: (v) => setState(() => _q = v),
          ),
          if (matches.isNotEmpty) ...[
            const SizedBox(height: 8),
            GxCard(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Column(children: [
                for (final v in matches)
                  ListTile(
                    dense: true,
                    leading: Avatar(name: v.member.name, photoPath: v.member.photoPath, size: 34),
                    title: Text(v.member.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text('${v.member.memberCode} · ${v.current?.planName ?? 'No plan'}'),
                    trailing: StatusChip(v.status, partPaid: v.partPaid),
                    onTap: () {
                      FocusScope.of(context).unfocus();
                      _process(v.member);
                    },
                  ),
              ]),
            ),
          ],
          const SizedBox(height: 10),
          for (final r in _results.take(5)) ...[_resultCard(context, r), const SizedBox(height: 8)],
          Text('Peak hours today',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: pal.muted)),
          const SizedBox(height: 6),
          GxCard(
            child: BarChart(
              values: hours,
              labels: const ['6a', '', '', '9a', '', '', '12p', '', '', '3p', '', '', '6p', '', '', '9p', ''],
              height: 60,
              color: GX.sky,
              highlightLast: false,
            ),
          ),
          const SizedBox(height: 10),
          if (todays.isNotEmpty) ...[
            const SectionTitle('Recent check-ins'),
            GxCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: Column(children: [
                for (final a in (todays..sort((x, y) => y.timestamp.compareTo(x.timestamp))).take(15))
                  if (app.memberById(a.memberId) != null)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      leading: Avatar(name: app.memberById(a.memberId)!.name, size: 30),
                      title: Text(app.memberById(a.memberId)!.name),
                      trailing: Text(fmtTime(DateTime.fromMillisecondsSinceEpoch(a.timestamp)),
                          style: TextStyle(color: pal.muted)),
                    ),
              ]),
            ),
          ],
        ],
      ),
    );
  }

  Widget _resultCard(BuildContext context, _Result r) {
    final app = context.read<AppState>();
    final v = r.view;
    if (r.ok) {
      final (bg, fg) = Soft.mint(context);
      return GxCard(
        leftBorder: GX.mint,
        child: Row(children: [
          Avatar(name: v.member.name, photoPath: v.member.photoPath),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(v.member.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
              Text('${v.current?.planName ?? 'No plan'} · ${v.daysLeft} days left',
                  style: TextStyle(fontSize: 11.5, color: context.pal.muted)),
            ]),
          ),
          Pill(r.duplicate ? 'Already in ${fmtTime(r.at)}' : 'Checked in ${fmtTime(r.at)}',
              bg: bg, fg: fg, icon: Icons.check_rounded),
        ]),
      );
    }
    final reason = switch (v.status) {
      MemberStatus.overdue =>
        'Expired ${-v.daysLeft} day${v.daysLeft == -1 ? '' : 's'} ago · ${app.money(v.dueAmount)} due',
      MemberStatus.frozen => 'Membership is frozen',
      MemberStatus.noPlan => 'No active plan',
      _ => '',
    };
    return GxCard(
      leftBorder: GX.coral,
      child: Column(children: [
        Row(children: [
          Avatar(name: v.member.name, photoPath: v.member.photoPath),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(v.member.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
              Text(reason, style: const TextStyle(fontSize: 11.5, color: GX.coral, fontWeight: FontWeight.w600)),
            ]),
          ),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: FilledButton(
              onPressed: () => Navigator.push(
                  context, MaterialPageRoute(builder: (_) => MemberProfileScreen(memberId: v.member.id!))),
              child: const Text('Collect & renew'),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: OutlinedButton(
              onPressed: () {
                setState(() => _results.remove(r));
                _process(v.member, force: true);
              },
              child: const Text('Allow once'),
            ),
          ),
        ]),
      ]),
    );
  }
}

class _ScanFrame extends StatelessWidget {
  const _ScanFrame();
  @override
  Widget build(BuildContext context) {
    Widget corner(Alignment a) {
      const s = BorderSide(color: GX.brand, width: 4);
      const n = BorderSide.none;
      final top = a.y < 0, left = a.x < 0;
      return Align(
        alignment: a,
        child: Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            border: Border(top: top ? s : n, bottom: top ? n : s, left: left ? s : n, right: left ? n : s),
            borderRadius: BorderRadius.only(
              topLeft: top && left ? const Radius.circular(10) : Radius.zero,
              topRight: top && !left ? const Radius.circular(10) : Radius.zero,
              bottomLeft: !top && left ? const Radius.circular(10) : Radius.zero,
              bottomRight: !top && !left ? const Radius.circular(10) : Radius.zero,
            ),
          ),
        ),
      );
    }

    return SizedBox(
      width: 130,
      height: 130,
      child: Stack(children: [
        corner(Alignment.topLeft),
        corner(Alignment.topRight),
        corner(Alignment.bottomLeft),
        corner(Alignment.bottomRight),
      ]),
    );
  }
}
