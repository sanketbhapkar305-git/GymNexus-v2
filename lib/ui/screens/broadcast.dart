import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/models.dart';
import '../../data/repository.dart';
import '../../logic/calc.dart';
import '../messages.dart';
import '../theme.dart';
import '../widgets/common.dart';

const _audiences = ['All active', 'Expiring (7 days)', 'Overdue', 'Birthday today'];

class BroadcastScreen extends StatefulWidget {
  const BroadcastScreen({super.key});
  @override
  State<BroadcastScreen> createState() => _BroadcastScreenState();
}

class _BroadcastScreenState extends State<BroadcastScreen> {
  String audience = _audiences.first;
  String tplKey = 'due';
  final _text = TextEditingController();
  bool _init = false;

  String _tplFor(AppState app, String key) {
    final p = app.profile ?? BusinessProfile();
    return switch (key) {
      'expiry' => p.expiryTemplate,
      'birthday' => p.birthdayTemplate,
      'welcome' => p.welcomeTemplate,
      _ => p.dueTemplate,
    };
  }

  List<MemberView> _list(AppState app) {
    final today = todayEpoch();
    final td = fromEpochDay(today);
    return app.viewsFor(app.locationId).where((v) {
      return switch (audience) {
        'Expiring (7 days)' => v.status == MemberStatus.expiring,
        'Overdue' => v.status == MemberStatus.overdue,
        'Birthday today' => v.member.dob != null &&
            fromEpochDay(v.member.dob!).month == td.month &&
            fromEpochDay(v.member.dob!).day == td.day,
        _ => v.status == MemberStatus.active || v.status == MemberStatus.expiring,
      };
    }).toList();
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    if (!_init) {
      _text.text = _tplFor(app, tplKey);
      _init = true;
    }
    final list = _list(app);
    return Scaffold(
      appBar: AppBar(title: const ScopedTitle('Broadcast')),
      bottomNavigationBar: SaveBar(
        label: 'Send on WhatsApp to ${list.length}',
        icon: Icons.campaign_rounded,
        onPressed: () {
          if (list.isEmpty) {
            snack(context, 'No members in this audience', error: true);
            return;
          }
          if (_text.text.trim().isEmpty) {
            snack(context, 'Message cannot be empty', error: true);
            return;
          }
          sendSequential(context, list, _text.text);
        },
      ),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        const SectionTitle('Audience'),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final a in _audiences)
            ChoiceChip(
              label: Text(a,
                  style: TextStyle(
                      color: a == audience ? Theme.of(context).colorScheme.onPrimary : context.pal.ink)),
              selected: a == audience,
              onSelected: (_) => setState(() => audience = a),
            ),
        ]),
        const SectionTitle('Template'),
        Wrap(spacing: 6, children: [
          for (final k in ['due', 'expiry', 'birthday', 'welcome'])
            ChoiceChip(
              label: Text(k[0].toUpperCase() + k.substring(1),
                  style: TextStyle(color: k == tplKey ? Theme.of(context).colorScheme.onPrimary : context.pal.ink)),
              selected: k == tplKey,
              onSelected: (_) => setState(() {
                tplKey = k;
                _text.text = _tplFor(app, k);
              }),
            ),
        ]),
        const SizedBox(height: 10),
        TextField(controller: _text, maxLines: 5, decoration: const InputDecoration(labelText: 'Message')),
        const SizedBox(height: 4),
        Text('Placeholders: {name} {plan} {gym} {location} {status} {date} {due}',
            style: TextStyle(fontSize: 11, color: context.pal.muted)),
        if (list.isNotEmpty) ...[
          const SectionTitle('Preview'),
          GxCard(child: Text(messageFor(app, list.first, _text.text))),
          SectionTitle('Recipients · ${list.length}'),
          GxCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: Column(children: [
              for (final v in list.take(100))
                ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Avatar(name: v.member.name, photoPath: v.member.photoPath, size: 34),
                    title: Text(v.member.name),
                    subtitle: Text(v.member.phone)),
            ]),
          ),
        ] else
          const EmptyState(icon: Icons.campaign_rounded, text: 'No members in this audience.'),
      ]),
    );
  }
}
