// Sharing, messaging links, file export and backups.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:excel/excel.dart' as xl;
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/backup.dart';
import '../data/repository.dart';
import '../logic/calc.dart';

class Messaging {
  static Future<bool> whatsapp(String phone, String text) async {
    final uri = Uri.parse('https://wa.me/${waPhone(phone)}?text=${Uri.encodeComponent(text)}');
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  static Future<bool> sms(String phone, String text) =>
      launchUrl(Uri(scheme: 'sms', path: normalizePhone(phone), queryParameters: {'body': text}));

  static Future<bool> call(String phone) => launchUrl(Uri(scheme: 'tel', path: normalizePhone(phone)));
}

class Exporter {
  static Future<Directory> _tmp() async {
    final d = await getTemporaryDirectory();
    final out = Directory(p.join(d.path, 'exports'));
    if (!out.existsSync()) out.createSync(recursive: true);
    return out;
  }

  static Future<File> writeTemp(String name, List<int> bytes) async {
    final f = File(p.join((await _tmp()).path, name));
    await f.writeAsBytes(bytes, flush: true);
    return f;
  }

  static Future<void> shareFile(File f, {String? text, String? mime}) async {
    await SharePlus.instance.share(ShareParams(files: [XFile(f.path, mimeType: mime)], text: text));
  }

  static Future<void> shareCsv(String name, List<List<Object?>> rows) async {
    final f = await writeTemp('$name.csv', utf8.encode(toCsv(rows)));
    await shareFile(f, mime: 'text/csv');
  }

  static Future<void> shareXlsx(String name, List<List<Object?>> rows) async {
    final book = xl.Excel.createExcel();
    final sheetName = book.getDefaultSheet() ?? 'Sheet1';
    final sheet = book[sheetName];
    for (final r in rows) {
      sheet.appendRow(r.map<xl.CellValue?>((c) {
        if (c == null) return null;
        if (c is int) return xl.IntCellValue(c);
        if (c is double) return xl.DoubleCellValue(c);
        return xl.TextCellValue(c.toString());
      }).toList());
    }
    final bytes = book.encode();
    if (bytes == null) return;
    final f = await writeTemp('$name.xlsx', bytes);
    await shareFile(f, mime: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet');
  }

  /// Reads an .xlsx/.csv file into a table of cells.
  static List<List<Object?>> readTable(String fileName, Uint8List bytes) {
    if (fileName.toLowerCase().endsWith('.csv')) {
      final text = utf8.decode(bytes, allowMalformed: true);
      return parseCsvTable(text);
    }
    final book = xl.Excel.decodeBytes(bytes);
    if (book.tables.isEmpty) return [];
    final sheet = book.tables.values.first;
    return sheet.rows
        .map((r) => r.map<Object?>((d) {
              final v = d?.value;
              return switch (v) {
                null => null,
                xl.TextCellValue() => v.value.text ?? '',
                xl.IntCellValue() => v.value,
                xl.DoubleCellValue() => v.value,
                xl.DateCellValue() => DateTime(v.year, v.month, v.day),
                xl.DateTimeCellValue() => DateTime(v.year, v.month, v.day),
                _ => v.toString(),
              };
            }).toList())
        .toList();
  }

  static List<List<Object?>> parseCsvTable(String text) {
    final cleaned = text.startsWith('\uFEFF') ? text.substring(1) : text;
    return parseCsvRows(cleaned);
  }
}

class BackupService {
  static Future<Directory> _autoDir() async {
    final d = await getApplicationDocumentsDirectory();
    final out = Directory(p.join(d.path, 'auto_backups'));
    if (!out.existsSync()) out.createSync(recursive: true);
    return out;
  }

  static Future<String> buildJson(AppState app) async =>
      encodeBackup(buildV2Backup(await app.db.dumpAll()));

  static String fileName() {
    final n = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    return 'GymNexus-backup-${n.year}${two(n.month)}${two(n.day)}-${two(n.hour)}${two(n.minute)}.json';
  }

  /// Opens the share sheet with the JSON (user can choose Google Drive).
  static Future<void> shareBackup(AppState app) async {
    final f = await Exporter.writeTemp(fileName(), utf8.encode(await buildJson(app)));
    await Exporter.shareFile(f, text: 'GymNexus backup', mime: 'application/json');
  }

  /// Saves via the system "save file" dialog (Files / Drive / Downloads).
  static Future<bool> saveBackupAs(AppState app) async {
    final bytes = Uint8List.fromList(utf8.encode(await buildJson(app)));
    final uri = await FilePicker.saveFile(fileName: fileName(), bytes: bytes, mimeType: 'application/json');
    return uri != null;
  }

  /// Daily automatic local copy (keeps last 7).
  static Future<void> autoBackupIfDue(AppState app) async {
    try {
      final last = app.lastAutoBackupMs ?? 0;
      final now = DateTime.now().millisecondsSinceEpoch;
      if (now - last < 24 * 3600 * 1000 || !app.onboarded) return;
      final dir = await _autoDir();
      await File(p.join(dir.path, fileName())).writeAsString(await buildJson(app), flush: true);
      await app.setLastAutoBackup(now);
      final files = dir.listSync().whereType<File>().where((f) => f.path.endsWith('.json')).toList()
        ..sort((a, b) => b.path.compareTo(a.path));
      for (final f in files.skip(7)) {
        f.deleteSync();
      }
    } catch (_) {/* best effort */}
  }

  static Future<List<File>> autoBackups() async {
    final dir = await _autoDir();
    return dir.listSync().whereType<File>().where((f) => f.path.endsWith('.json')).toList()
      ..sort((a, b) => b.path.compareTo(a.path));
  }

  /// Lets the user pick a backup JSON and returns its text.
  static Future<String?> pickBackupText() async {
    final files = await FilePicker.pickFiles(type: FileType.any);
    if (files.isEmpty) return null;
    final bytes = await files.first.xFile.readAsBytes();
    return utf8.decode(bytes, allowMalformed: true);
  }
}
