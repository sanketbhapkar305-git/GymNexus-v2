import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../data/repository.dart';
import '../../logic/calc.dart';
import '../../services/share_export.dart';
import '../format.dart';
import '../theme.dart';
import '../widgets/common.dart';

String qrPayload(int memberId, int locationId) => 'GNX:$memberId:$locationId';

class MembershipCardScreen extends StatefulWidget {
  const MembershipCardScreen({super.key, required this.memberId});
  final int memberId;
  @override
  State<MembershipCardScreen> createState() => _MembershipCardScreenState();
}

class _MembershipCardScreenState extends State<MembershipCardScreen> {
  final _key = GlobalKey();

  Future<void> _share({required bool save}) async {
    final app = context.read<AppState>();
    try {
      final boundary = _key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await boundary.toImage(pixelRatio: 3);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) return;
      final m = app.memberById(widget.memberId)!;
      final f = await Exporter.writeTemp('GymNexus-card-${m.memberCode}.png', data.buffer.asUint8List());
      await Exporter.shareFile(f,
          mime: 'image/png', text: save ? null : 'Your ${app.profile?.name ?? ''} membership card');
    } catch (e) {
      if (mounted) snack(context, 'Could not create image: $e', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final v = app.view(widget.memberId);
    if (v == null) return const Scaffold();
    final m = v.member;
    final loc = app.locationById(m.locationId);
    final (chipBg, chipFg) = switch (v.status) {
      MemberStatus.active || MemberStatus.expiring => (const Color(0x4D4DB98D), const Color(0xFFB7F0D6)),
      MemberStatus.frozen => (const Color(0x4D5FA8E0), const Color(0xFFCDE2F5)),
      _ => (const Color(0x4DE4707A), const Color(0xFFFFC7CC)),
    };
    return Scaffold(
      appBar: AppBar(title: const Text('Membership card')),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 24, 20, 24), children: [
        Center(
          child: RepaintBoundary(
            key: _key,
            child: Container(
              width: 320,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                boxShadow: const [BoxShadow(color: Color(0x4D111827), blurRadius: 30, offset: Offset(0, 14))],
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF111827), Color(0xFF2A2F6B), Color(0xFF5A4AC6)],
                      stops: [0, 0.6, 1],
                    ),
                  ),
                  child: Column(children: [
                    Row(children: [
                      const GymLogo(size: 34),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(app.profile?.name ?? '',
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14)),
                          Text(loc?.address.isNotEmpty == true ? '${loc!.name}, ${loc.address}' : (loc?.name ?? ''),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 11)),
                        ]),
                      ),
                      Pill(statusLabel(v.status).toUpperCase(), bg: chipBg, fg: chipFg),
                    ]),
                    const SizedBox(height: 18),
                    Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('MEMBER', style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 11)),
                          Text(m.name,
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 20)),
                          Text(m.memberCode, style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 12)),
                        ]),
                      ),
                      Avatar(name: m.name, photoPath: m.photoPath, size: 52, border: true),
                    ]),
                  ]),
                ),
                Container(
                  color: Colors.white,
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                  child: Row(children: [
                    Container(
                      decoration: BoxDecoration(
                          border: Border.all(color: const Color(0xFFD8D3E4)), borderRadius: BorderRadius.circular(10)),
                      child: QrImageView(
                        data: qrPayload(m.id!, m.locationId),
                        size: 116,
                        padding: const EdgeInsets.all(6),
                        backgroundColor: Colors.white,
                        eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: GX.navy),
                        dataModuleStyle:
                            const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: GX.navy),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text('Plan', style: TextStyle(color: Color(0xFF62677D), fontSize: 11)),
                        Text(v.current?.planName ?? 'No plan',
                            style: const TextStyle(color: Color(0xFF1F2233), fontWeight: FontWeight.w700, fontSize: 13)),
                        const SizedBox(height: 6),
                        const Text('Valid till', style: TextStyle(color: Color(0xFF62677D), fontSize: 11)),
                        Text(v.current == null ? '—' : fmtDay(v.current!.endDate),
                            style: const TextStyle(color: Color(0xFF1F2233), fontWeight: FontWeight.w700, fontSize: 13)),
                      ]),
                    ),
                  ]),
                ),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text('Show this QR at the front desk to check in',
            textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: context.pal.muted)),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                  backgroundColor: GX.whatsapp, foregroundColor: Colors.white, padding: const EdgeInsets.all(13)),
              onPressed: () => _share(save: false),
              icon: const Icon(Icons.share_rounded),
              label: const Text('Send on WhatsApp'),
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
              onPressed: () => _share(save: true),
              style: OutlinedButton.styleFrom(padding: const EdgeInsets.all(13)),
              child: const Icon(Icons.download_rounded)),
        ]),
        const SizedBox(height: 6),
        Text('The share sheet opens — pick WhatsApp and the member\'s chat.',
            textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: context.pal.muted)),
      ]),
    );
  }
}
