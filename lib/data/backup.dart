// Backup format (pure Dart): build v2 JSON and parse v2 / v1 JSON into table rows.
import 'dart:convert';

import '../logic/calc.dart';
import 'db.dart';

const backupApp = 'GymNexus';
const backupVersion = 2;

class BackupFormatException implements Exception {
  final String message;
  BackupFormatException(this.message);
  @override
  String toString() => message;
}

/// Builds the v2 backup document. Local file paths (logo, photos) are omitted
/// because they are not portable between devices.
Map<String, Object?> buildV2Backup(Map<String, List<Map<String, Object?>>> tables,
    {DateTime? now}) {
  final out = <String, Object?>{};
  for (final t in tableNames) {
    out[t] = (tables[t] ?? const []).map((r) {
      final m = Map<String, Object?>.from(r);
      if (m.containsKey('logoPath')) m['logoPath'] = null;
      if (m.containsKey('photoPath')) m['photoPath'] = null;
      return m;
    }).toList();
  }
  return {
    'app': backupApp,
    'version': backupVersion,
    'exportedAt': (now ?? DateTime.now()).toIso8601String(),
    'tables': out,
  };
}

String encodeBackup(Map<String, Object?> doc) =>
    const JsonEncoder.withIndent(' ').convert(doc);

class ParsedBackup {
  final int version;
  final Map<String, List<Map<String, Object?>>> tables;
  ParsedBackup(this.version, this.tables);
  int count(String t) => tables[t]?.length ?? 0;
}

ParsedBackup parseBackup(String jsonText) {
  final Object? decoded;
  try {
    decoded = jsonDecode(jsonText);
  } catch (_) {
    throw BackupFormatException('This file is not valid JSON.');
  }
  if (decoded is! Map) throw BackupFormatException('Not a GymNexus backup.');
  final doc = decoded.cast<String, Object?>();
  if (doc['app'] != backupApp) throw BackupFormatException('Not a GymNexus backup file.');
  final v = (doc['version'] as num?)?.toInt() ?? 0;
  if (v == 2) return ParsedBackup(2, _parseV2(doc));
  if (v == 1) return ParsedBackup(1, mapV1Backup(doc));
  throw BackupFormatException('Unsupported backup version $v.');
}

Map<String, List<Map<String, Object?>>> _parseV2(Map<String, Object?> doc) {
  final tables = (doc['tables'] as Map?)?.cast<String, Object?>() ?? {};
  final out = <String, List<Map<String, Object?>>>{};
  for (final t in tableNames) {
    final rows = tables[t] as List? ?? const [];
    out[t] = rows.map((r) => (r as Map).cast<String, Object?>()).toList();
  }
  return out;
}

List<Map<String, Object?>> _list(Object? v) =>
    (v as List? ?? const []).map((e) => (e as Map).cast<String, Object?>()).toList();

int? _int(Object? v) {
  if (v == null) return null;
  if (v is num) return v.toInt();
  if (v is bool) return v ? 1 : 0;
  return int.tryParse(v.toString());
}

double _dbl(Object? v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}') ?? 0;
String _str(Object? v) => v?.toString() ?? '';
int _bool(Object? v, {bool def = true}) {
  if (v == null) return def ? 1 : 0;
  if (v is bool) return v ? 1 : 0;
  if (v is num) return v != 0 ? 1 : 0;
  return v.toString().toLowerCase() == 'true' ? 1 : 0;
}

/// Maps the v1 (native Android app) backup format to v2 table rows.
/// v1 dates are epoch days, the same unit v2 uses.
Map<String, List<Map<String, Object?>>> mapV1Backup(Map<String, Object?> doc) {
  final profile = (doc['profile'] as Map?)?.cast<String, Object?>() ?? {};
  final out = <String, List<Map<String, Object?>>>{for (final t in tableNames) t: []};
  out['profile'] = [
    {
      'id': 1,
      'name': _str(profile['name']),
      'ownerName': _str(profile['ownerName']),
      'phone': _str(profile['phone']),
      'email': _str(profile['email']),
      'logoPath': null,
      'currency': _str(profile['currency']).isEmpty ? '₹' : _str(profile['currency']),
      'dueTemplate': _str(profile['reminderTemplate']).isEmpty
          ? defaultDueTemplate
          : _str(profile['reminderTemplate']),
      'expiryTemplate': defaultExpiryTemplate,
      'birthdayTemplate': defaultBirthdayTemplate,
      'welcomeTemplate': defaultWelcomeTemplate,
    }
  ];
  out['locations'] = _list(doc['locations'])
      .map((l) => <String, Object?>{
            'id': _int(l['id']),
            'name': _str(l['name']),
            'address': _str(l['address']),
            'phone': _str(l['phone']),
            'createdAt': _int(l['createdAt']) ?? DateTime.now().millisecondsSinceEpoch,
          })
      .toList();
  final members = _list(doc['members'])
    ..sort((a, b) => (_int(a['id']) ?? 0).compareTo(_int(b['id']) ?? 0));
  var n = 0;
  out['members'] = members.map((m) {
    n++;
    return <String, Object?>{
      'id': _int(m['id']),
      'memberCode': memberCodeFor(n),
      'locationId': _int(m['locationId']),
      'name': _str(m['name']),
      'phone': _str(m['phone']),
      'altPhone': _str(m['altPhone']),
      'email': _str(m['email']),
      'address': _str(m['address']),
      'gender': _str(m['gender']),
      'dob': _int(m['dob']),
      'joinDate': _int(m['join']) ?? todayEpoch(),
      'emergencyName': _str(m['emergencyName']),
      'emergencyPhone': _str(m['emergencyPhone']),
      'healthNotes': _str(m['healthNotes']),
      'photoPath': null,
      'active': _bool(m['active']),
    };
  }).toList();
  out['plans'] = _list(doc['plans'])
      .map((p) => <String, Object?>{
            'id': _int(p['id']),
            'locationId': _int(p['locationId']),
            'name': _str(p['name']),
            'durationDays': _int(p['durationDays']) ?? 30,
            'price': _dbl(p['price']),
            'archived': _bool(p['archived'], def: false),
          })
      .toList();
  out['subscriptions'] = _list(doc['subscriptions'])
      .map((s) => <String, Object?>{
            'id': _int(s['id']),
            'memberId': _int(s['memberId']),
            'locationId': _int(s['locationId']),
            'planId': _int(s['planId']),
            'planName': _str(s['planName']),
            'startDate': _int(s['start']),
            'endDate': _int(s['end']),
            'amount': _dbl(s['amount']),
            'discount': _dbl(s['discount']),
            'admissionFee': 0.0,
            'status': _str(s['status']).isEmpty ? subActive : _str(s['status']).toUpperCase(),
            'frozenOn': _int(s['frozenOn']),
          })
      .toList();
  out['payments'] = _list(doc['payments'])
      .map((p) => <String, Object?>{
            'id': _int(p['id']),
            'subscriptionId': _int(p['subscriptionId']),
            'memberId': _int(p['memberId']),
            'locationId': _int(p['locationId']),
            'amount': _dbl(p['amount']),
            'date': _int(p['day']),
            'mode': _str(p['mode']).isEmpty ? 'Cash' : _str(p['mode']),
            'receiptNo': _str(p['receiptNo']),
            'note': _str(p['note']),
          })
      .toList();
  return out;
}
