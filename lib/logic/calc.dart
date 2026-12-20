// Pure Dart business logic for GymNexus (no Flutter imports, unit-testable).
import 'package:csv/csv.dart';

// ---------------------------------------------------------------- dates
final DateTime _epoch = DateTime.utc(1970, 1, 1);

/// Days since 1970-01-01 for the calendar date of [d] (time part ignored).
int epochDay(DateTime d) =>
    DateTime.utc(d.year, d.month, d.day).difference(_epoch).inDays;

/// Calendar date (local, midnight) for an epoch day.
DateTime fromEpochDay(int day) {
  final u = _epoch.add(Duration(days: day));
  return DateTime(u.year, u.month, u.day);
}

int todayEpoch([DateTime? now]) => epochDay(now ?? DateTime.now());

/// Epoch day of the first day of the month containing [day], shifted by [monthOffset].
int monthStart(int day, [int monthOffset = 0]) {
  final d = fromEpochDay(day);
  return epochDay(DateTime(d.year, d.month + monthOffset, 1));
}

/// Year*12+month key for grouping.
int monthKey(int day) {
  final d = fromEpochDay(day);
  return d.year * 12 + (d.month - 1);
}

// ---------------------------------------------------------------- status
enum MemberStatus { active, expiring, overdue, frozen, noPlan }

const String subActive = 'ACTIVE';
const String subFrozen = 'FROZEN';
const String subEnded = 'ENDED';

/// Minimal subscription view used by the calculators.
class SubLite {
  final int id;
  final int start;
  final int end;
  final double amount;
  final double discount;
  final double admissionFee;
  final String status;
  final int? frozenOn;
  const SubLite({
    required this.id,
    required this.start,
    required this.end,
    this.amount = 0,
    this.discount = 0,
    this.admissionFee = 0,
    this.status = subActive,
    this.frozenOn,
  });
}

/// Current subscription = not-ENDED subscription with the latest end date.
T? currentSubOf<T>(Iterable<T> subs, SubLite Function(T) view) {
  T? best;
  int bestEnd = -1 << 31;
  for (final s in subs) {
    final v = view(s);
    if (v.status == subEnded) continue;
    if (best == null || v.end > bestEnd) {
      best = s;
      bestEnd = v.end;
    }
  }
  return best;
}

int daysLeft(SubLite sub, int today) => sub.end - today;

MemberStatus statusOf(SubLite? sub, int today) {
  if (sub == null) return MemberStatus.noPlan;
  if (sub.status == subFrozen) return MemberStatus.frozen;
  if (sub.end < today) return MemberStatus.overdue;
  if (daysLeft(sub, today) <= 7) return MemberStatus.expiring;
  return MemberStatus.active;
}

/// Amount payable for a subscription.
double payable(SubLite sub) => sub.amount - sub.discount + sub.admissionFee;

/// balance = max(0, amount - discount + admissionFee - paid)
double balanceOf(SubLite sub, double paid) {
  final b = payable(sub) - paid;
  return b > 0.0001 ? b : 0;
}

bool isPartPaid(SubLite? sub, double paid) =>
    sub != null && balanceOf(sub, paid) > 0 && paid > 0;

String statusLabel(MemberStatus s) => switch (s) {
      MemberStatus.active => 'Active',
      MemberStatus.expiring => 'Expiring',
      MemberStatus.overdue => 'Overdue',
      MemberStatus.frozen => 'Frozen',
      MemberStatus.noPlan => 'No plan',
    };

// ---------------------------------------------------------------- freeze
/// End date after unfreezing: extended by the number of frozen days.
int unfreezeEnd({required int end, required int frozenOn, required int today}) {
  final frozenDays = today - frozenOn;
  return end + (frozenDays > 0 ? frozenDays : 0);
}

/// Plan end date (inclusive model: a 30-day plan from day S ends S+30).
int planEnd(int start, int durationDays) => start + durationDays;

/// Start date for a renewal: day after the current end, or today if already expired long ago.
int renewalStart(int? currentEnd, int today) {
  if (currentEnd == null) return today;
  return currentEnd + 1 >= today ? currentEnd + 1 : today;
}

// ---------------------------------------------------------------- templates
const defaultDueTemplate =
    'Hi {name}, your {plan} membership at {gym} ({location}) is {status}. Due: {due}. Valid till {date}. Please renew soon. Thank you!';
const defaultExpiryTemplate =
    'Hi {name}, your {plan} membership at {gym} expires on {date}. Renew now to keep training without a break!';
const defaultBirthdayTemplate =
    'Happy birthday {name}! 🎉 Wishing you a strong and healthy year ahead. – Team {gym}';
const defaultWelcomeTemplate =
    'Welcome to {gym}, {name}! Your {plan} membership is active till {date}. See you at {location}!';

String fillTemplate(String tpl, Map<String, String> values) {
  var out = tpl;
  values.forEach((k, v) => out = out.replaceAll('{$k}', v));
  return out;
}

// ---------------------------------------------------------------- codes
String _letters(String s) =>
    s.toUpperCase().replaceAll(RegExp(r'[^A-Z]'), '');

String receiptPrefix(String locationName) {
  final l = _letters(locationName);
  return (l.length >= 2 ? l.substring(0, 2) : '${l}XX'.substring(0, 2));
}

/// Next receipt number for a location, e.g. BN-0001 for "Baner".
String nextReceiptNo(String locationName, Iterable<String?> existing) {
  final prefix = receiptPrefix(locationName);
  var maxN = 0;
  final re = RegExp('^${RegExp.escape(prefix)}-(\\d+)\$');
  for (final e in existing) {
    if (e == null) continue;
    final m = re.firstMatch(e.trim());
    if (m != null) {
      final n = int.parse(m.group(1)!);
      if (n > maxN) maxN = n;
    }
  }
  return '$prefix-${(maxN + 1).toString().padLeft(4, '0')}';
}

String memberCodeFor(int n) => 'GNX-${n.toString().padLeft(4, '0')}';

String nextMemberCode(Iterable<String?> existing) {
  var maxN = 0;
  final re = RegExp(r'^GNX-(\d+)$');
  for (final e in existing) {
    final m = e == null ? null : re.firstMatch(e);
    if (m != null) {
      final n = int.parse(m.group(1)!);
      if (n > maxN) maxN = n;
    }
  }
  return memberCodeFor(maxN + 1);
}

// ---------------------------------------------------------------- validation
String digitsOnly(String s) => s.replaceAll(RegExp(r'\D'), '');

/// Normalises an Indian mobile to 10 digits (drops +91 / leading 0).
String normalizePhone(String s) {
  var d = digitsOnly(s);
  if (d.length == 12 && d.startsWith('91')) d = d.substring(2);
  if (d.length == 11 && d.startsWith('0')) d = d.substring(1);
  return d;
}

bool isValidMobile(String s) => RegExp(r'^\d{10}$').hasMatch(normalizePhone(s));

/// Phone for wa.me links (country code 91 if 10 digits).
String waPhone(String s) {
  final d = normalizePhone(s);
  return d.length == 10 ? '91$d' : d;
}

String initials(String name) {
  final parts =
      name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
  return (parts.first.substring(0, 1) + parts.last.substring(0, 1))
      .toUpperCase();
}

// ---------------------------------------------------------------- body
double? bmi(double? weightKg, double? heightCm) {
  if (weightKg == null || heightCm == null || heightCm <= 0) return null;
  final m = heightCm / 100;
  return weightKg / (m * m);
}

// ---------------------------------------------------------------- attendance
/// Consecutive-day streak ending today (or yesterday if not yet checked in today).
int attendanceStreak(Iterable<int> days, int today) {
  final set = days.toSet();
  var d = set.contains(today) ? today : today - 1;
  var n = 0;
  while (set.contains(d)) {
    n++;
    d--;
  }
  return n;
}

/// True if a check-in at [nowMs] would duplicate one within the last hour.
bool isDuplicateCheckin(Iterable<int> previousMs, int nowMs) =>
    previousMs.any((t) => nowMs - t >= 0 && nowMs - t < 3600 * 1000);

// ---------------------------------------------------------------- import
class ImportRow {
  final String name;
  final String phone;
  final String email;
  final String gender;
  final int? joinDate;
  final String plan;
  const ImportRow(
      {required this.name,
      required this.phone,
      this.email = '',
      this.gender = '',
      this.joinDate,
      this.plan = ''});
}

class ImportResult {
  final List<ImportRow> rows;
  final List<String> skipped;
  const ImportResult(this.rows, this.skipped);
}

/// Parses dd/mm/yyyy, dd-mm-yyyy, yyyy-mm-dd, d MMM yyyy or Excel serial numbers.
int? parseLooseDate(Object? v) {
  if (v == null) return null;
  if (v is DateTime) return epochDay(v);
  if (v is num) {
    if (v > 20000 && v < 80000) {
      // Excel serial date (1899-12-30 base)
      return epochDay(DateTime.utc(1899, 12, 30).add(Duration(days: v.toInt())));
    }
    return null;
  }
  final s = v.toString().trim();
  if (s.isEmpty) return null;
  final n = num.tryParse(s);
  if (n != null) return parseLooseDate(n);
  var m = RegExp(r'^(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})').firstMatch(s);
  if (m != null) {
    return _safeDate(int.parse(m.group(1)!), int.parse(m.group(2)!),
        int.parse(m.group(3)!));
  }
  m = RegExp(r'^(\d{1,2})[-/.](\d{1,2})[-/.](\d{2,4})$').firstMatch(s);
  if (m != null) {
    var y = int.parse(m.group(3)!);
    if (y < 100) y += 2000;
    return _safeDate(y, int.parse(m.group(2)!), int.parse(m.group(1)!));
  }
  const months = [
    'jan', 'feb', 'mar', 'apr', 'may', 'jun',
    'jul', 'aug', 'sep', 'oct', 'nov', 'dec'
  ];
  m = RegExp(r'^(\d{1,2})[\s-]+([A-Za-z]{3})[A-Za-z]*[\s-,]+(\d{4})$')
      .firstMatch(s);
  if (m != null) {
    final mi = months.indexOf(m.group(2)!.toLowerCase());
    if (mi >= 0) {
      return _safeDate(int.parse(m.group(3)!), mi + 1, int.parse(m.group(1)!));
    }
  }
  return null;
}

int? _safeDate(int y, int mo, int d) {
  if (mo < 1 || mo > 12 || d < 1 || d > 31 || y < 1900 || y > 2200) {
    return null;
  }
  return epochDay(DateTime(y, mo, d));
}

/// Converts a table (first row = headers) into import rows.
/// Required columns: Name, Phone. Optional: Email, Gender, Join date, Plan.
ImportResult parseImportTable(List<List<Object?>> table) {
  if (table.isEmpty) return const ImportResult([], ['File is empty']);
  final header =
      table.first.map((h) => (h ?? '').toString().trim().toLowerCase()).toList();
  int col(List<String> names) {
    for (var i = 0; i < header.length; i++) {
      final h = header[i].replaceAll(RegExp(r'[^a-z]'), '');
      if (names.contains(h)) return i;
    }
    return -1;
  }

  final iName = col(['name', 'fullname', 'membername']);
  final iPhone = col(['phone', 'mobile', 'phonenumber', 'mobilenumber', 'contact']);
  final iEmail = col(['email', 'emailid']);
  final iGender = col(['gender', 'sex']);
  final iJoin = col(['joindate', 'joiningdate', 'join', 'joined', 'dateofjoining']);
  final iPlan = col(['plan', 'membership', 'planname']);
  if (iName < 0 || iPhone < 0) {
    return const ImportResult([], ['Header row must contain Name and Phone columns']);
  }
  String cell(List<Object?> r, int i) =>
      (i < 0 || i >= r.length || r[i] == null) ? '' : r[i].toString().trim();

  final rows = <ImportRow>[];
  final skipped = <String>[];
  for (var r = 1; r < table.length; r++) {
    final row = table[r];
    if (row.every((c) => c == null || c.toString().trim().isEmpty)) continue;
    final name = cell(row, iName);
    var phoneRaw = cell(row, iPhone);
    if (phoneRaw.endsWith('.0')) phoneRaw = phoneRaw.substring(0, phoneRaw.length - 2);
    final phone = normalizePhone(phoneRaw);
    if (name.isEmpty || phone.isEmpty) {
      skipped.add('Row ${r + 1}: missing ${name.isEmpty ? 'name' : 'phone'}');
      continue;
    }
    final g = cell(row, iGender).toLowerCase();
    rows.add(ImportRow(
      name: name,
      phone: phone,
      email: cell(row, iEmail),
      gender: g.startsWith('m')
          ? 'Male'
          : g.startsWith('f')
              ? 'Female'
              : (g.isEmpty ? '' : 'Other'),
      joinDate: iJoin < 0 || iJoin >= row.length ? null : parseLooseDate(row[iJoin]),
      plan: cell(row, iPlan),
    ));
  }
  return ImportResult(rows, skipped);
}

List<List<Object?>> parseCsvRows(String text) {
  final cleaned = text.startsWith('\uFEFF') ? text.substring(1) : text;
  final table = Csv(autoDetect: true).decode(cleaned);
  return table.map((r) => r.map((c) => c as Object?).toList()).toList();
}

ImportResult parseImportCsv(String text) => parseImportTable(parseCsvRows(text));

String toCsv(List<List<Object?>> rows) =>
    Csv().encode(rows.map((r) => r.map((c) => c ?? '').toList()).toList());

// ---------------------------------------------------------------- money
String formatIndianNumber(num value) {
  final neg = value < 0;
  final n = value.abs().round();
  final s = n.toString();
  if (s.length <= 3) return (neg ? '-' : '') + s;
  final last3 = s.substring(s.length - 3);
  var rest = s.substring(0, s.length - 3);
  final parts = <String>[];
  while (rest.length > 2) {
    parts.insert(0, rest.substring(rest.length - 2));
    rest = rest.substring(0, rest.length - 2);
  }
  if (rest.isNotEmpty) parts.insert(0, rest);
  return '${neg ? '-' : ''}${parts.join(',')},$last3';
}

/// Percentage change, null when previous is 0.
double? pctChange(double current, double previous) {
  if (previous <= 0) return null;
  return (current - previous) / previous * 100;
}
