import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repository.dart';
import '../../logic/calc.dart';
import '../../services/share_export.dart';
import '../format.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Import members from .xlsx or .csv: Name, Phone, Email, Gender, Join date, Plan.
class ImportMembersScreen extends StatefulWidget {
  const ImportMembersScreen({super.key});
  @override
  State<ImportMembersScreen> createState() => _ImportMembersScreenState();
}

class _ImportMembersScreenState extends State<ImportMembersScreen> {
  ImportResult? result;
  String? fileName;
  bool busy = false;
  int? targetLoc;

  Future<void> _pick() async {
    try {
      final files = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['xlsx', 'csv']);
      if (files.isEmpty) return;
      final f = files.first;
      setState(() => busy = true);
      final bytes = await f.xFile.readAsBytes();
      final table = Exporter.readTable(f.name, bytes);
      setState(() {
        fileName = f.name;
        result = parseImportTable(table);
        busy = false;
      });
    } catch (e) {
      setState(() => busy = false);
      if (mounted) snack(context, 'Could not read file: $e', error: true);
    }
  }

  Future<void> _import() async {
    final r = result;
    if (r == null || r.rows.isEmpty) {
      snack(context, 'Pick a file with at least one valid row first', error: true);
      return;
    }
    final app = context.read<AppState>();
    final ok = await confirm(context, 'Import ${r.rows.length} members?',
        'They will be added to ${app.locationById(targetLoc ?? app.locationId)?.name}. ${r.skipped.length} rows will be skipped.',
        ok: 'Import');
    if (!ok) return;
    setState(() => busy = true);
    final n = await app.importMembers(r.rows, targetLoc ?? app.locationId);
    if (!mounted) return;
    setState(() => busy = false);
    snack(context, 'Imported $n members${r.skipped.isEmpty ? '' : ', skipped ${r.skipped.length}'}');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final pal = context.pal;
    final r = result;
    return Scaffold(
      appBar: AppBar(title: const Text('Import members')),
      bottomNavigationBar: SaveBar(
          label: r == null ? 'Import' : 'Import ${r.rows.length} members',
          icon: Icons.upload_rounded,
          onPressed: _import),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        GxCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Excel (.xlsx) or CSV', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            const SizedBox(height: 4),
            Text(
                'First row must be headers. Columns: Name, Phone (required), Email, Gender, Join date, Plan (optional). '
                'Rows without name or phone are skipped. Plan names must match a plan at the selected location.',
                style: TextStyle(color: pal.muted, fontSize: 12.5)),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              initialValue: targetLoc ?? app.locationId,
              decoration: const InputDecoration(labelText: 'Import into location'),
              items: [for (final l in app.locations) DropdownMenuItem(value: l.id, child: Text(l.name))],
              onChanged: (v) => setState(() => targetLoc = v),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
                onPressed: busy ? null : _pick,
                icon: const Icon(Icons.folder_open_rounded),
                label: Text(fileName ?? 'Choose file')),
          ]),
        ),
        if (busy) const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
        if (r != null) ...[
          SectionTitle('Preview · ${r.rows.length} valid · ${r.skipped.length} skipped'),
          GxCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: Column(children: [
              for (final row in r.rows.take(50))
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Avatar(name: row.name, size: 34),
                  title: Text(row.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text([
                    row.phone,
                    if (row.gender.isNotEmpty) row.gender,
                    if (row.joinDate != null) 'joined ${fmtDay(row.joinDate!)}',
                    if (row.plan.isNotEmpty) row.plan,
                  ].join(' · ')),
                ),
              if (r.rows.length > 50) Padding(padding: const EdgeInsets.all(8), child: Text('+ ${r.rows.length - 50} more')),
            ]),
          ),
          if (r.skipped.isNotEmpty) ...[
            const SectionTitle('Skipped rows'),
            GxCard(
                child: Text(r.skipped.take(30).join('\n'),
                    style: const TextStyle(color: GX.coral, fontSize: 12.5, fontWeight: FontWeight.w600))),
          ],
        ],
      ]),
    );
  }
}
