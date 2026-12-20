// App state + repository: in-memory cache of all tables backed by SQLite.
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../logic/calc.dart';
import 'db.dart';
import 'models.dart';

const defaultPlans = [
  ['Monthly', 30, 1500.0],
  ['Quarterly', 90, 4000.0],
  ['Half-yearly', 180, 7500.0],
  ['Yearly', 365, 14000.0],
];

class AppState extends ChangeNotifier {
  AppState(this.db, this.prefs);
  final AppDb db;
  final SharedPreferences prefs;

  BusinessProfile? profile;
  List<Location> locations = [];
  List<Member> members = [];
  List<Plan> plans = [];
  List<Subscription> subs = [];
  List<Payment> payments = [];
  List<Attendance> attendance = [];
  List<Enquiry> enquiries = [];
  List<Expense> expenses = [];
  List<Trainer> trainers = [];
  List<PtPackage> pts = [];
  List<BodyProgress> body = [];

  bool get onboarded => profile != null && profile!.name.isNotEmpty && locations.isNotEmpty;

  // ------------------------------------------------------------ settings
  ThemeMode get themeMode => switch (prefs.getString('theme')) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };
  Future<void> setThemeMode(ThemeMode m) async {
    await prefs.setString('theme', m.name);
    notifyListeners();
  }

  bool get hideRevenue => prefs.getBool('hideRevenue') ?? false;
  Future<void> setHideRevenue(bool v) async {
    await prefs.setBool('hideRevenue', v);
    notifyListeners();
  }

  bool get lockEnabled => prefs.getBool('lockEnabled') ?? false;
  String? get pinHash => prefs.getString('pinHash');
  bool get biometricEnabled => prefs.getBool('biometric') ?? false;
  Future<void> setLock({required bool enabled, String? pinHash, bool? biometric}) async {
    await prefs.setBool('lockEnabled', enabled);
    if (pinHash != null) await prefs.setString('pinHash', pinHash);
    if (!enabled) await prefs.remove('pinHash');
    if (biometric != null) await prefs.setBool('biometric', biometric);
    notifyListeners();
  }

  int get notifyHour => prefs.getInt('notifyHour') ?? 9;
  int get notifyMinute => prefs.getInt('notifyMinute') ?? 0;
  bool get notifyEnabled => prefs.getBool('notifyEnabled') ?? true;
  Future<void> setNotify({bool? enabled, int? hour, int? minute}) async {
    if (enabled != null) await prefs.setBool('notifyEnabled', enabled);
    if (hour != null) await prefs.setInt('notifyHour', hour);
    if (minute != null) await prefs.setInt('notifyMinute', minute);
    notifyListeners();
  }

  int? get lastAutoBackupMs => prefs.getInt('lastAutoBackup');
  Future<void> setLastAutoBackup(int ms) => prefs.setInt('lastAutoBackup', ms);

  // ------------------------------------------------------------ location
  int? _selectedLocationId;
  int get locationId {
    final id = _selectedLocationId ?? prefs.getInt('locationId');
    if (id != null && locations.any((l) => l.id == id)) return id;
    return locations.isEmpty ? 0 : locations.first.id!;
  }

  Location? get location => locations.where((l) => l.id == locationId).firstOrNull;
  String get locationName => location?.name ?? '';

  /// Dashboard/reports may show all locations.
  bool allLocations = false;

  Future<void> selectLocation(int? id) async {
    if (id == null) {
      allLocations = true;
    } else {
      allLocations = false;
      _selectedLocationId = id;
      await prefs.setInt('locationId', id);
    }
    notifyListeners();
  }

  Location? locationById(int id) => locations.where((l) => l.id == id).firstOrNull;

  // ------------------------------------------------------------ load
  Future<void> load() async {
    final pr = await db.all('profile');
    profile = pr.isEmpty ? null : BusinessProfile.fromMap(pr.first);
    locations = (await db.all('locations')).map(Location.fromMap).toList();
    members = (await db.all('members')).map(Member.fromMap).toList();
    plans = (await db.all('plans')).map(Plan.fromMap).toList();
    subs = (await db.all('subscriptions')).map(Subscription.fromMap).toList();
    payments = (await db.all('payments')).map(Payment.fromMap).toList();
    attendance = (await db.all('attendance')).map(Attendance.fromMap).toList();
    enquiries = (await db.all('enquiries')).map(Enquiry.fromMap).toList();
    expenses = (await db.all('expenses')).map(Expense.fromMap).toList();
    trainers = (await db.all('trainers')).map(Trainer.fromMap).toList();
    pts = (await db.all('pt_packages')).map(PtPackage.fromMap).toList();
    body = (await db.all('body_progress')).map(BodyProgress.fromMap).toList();
    _viewCache = null;
    notifyListeners();
  }

  Future<void> _reload() => load();

  // ------------------------------------------------------------ derived
  Map<int, MemberView>? _viewCache;
  int _viewDay = -1;

  Map<int, MemberView> get _views {
    final today = todayEpoch();
    if (_viewCache != null && _viewDay == today) return _viewCache!;
    final subsByMember = <int, List<Subscription>>{};
    for (final s in subs) {
      subsByMember.putIfAbsent(s.memberId, () => []).add(s);
    }
    final paidBySub = <int, double>{};
    for (final pay in payments) {
      if (pay.subscriptionId != null) {
        paidBySub[pay.subscriptionId!] = (paidBySub[pay.subscriptionId!] ?? 0) + pay.amount;
      }
    }
    final out = <int, MemberView>{};
    for (final m in members) {
      final cur = currentSubOf<Subscription>(subsByMember[m.id] ?? const [], (s) => s.lite);
      out[m.id!] = MemberView(m, cur, cur == null ? 0 : (paidBySub[cur.id] ?? 0), today);
    }
    _viewCache = out;
    _viewDay = today;
    return out;
  }

  @override
  void notifyListeners() {
    _viewCache = null;
    super.notifyListeners();
  }

  MemberView? view(int memberId) => _views[memberId];

  /// Active (non-deactivated) members of a location (or all when [locId] is null).
  List<MemberView> viewsFor(int? locId, {bool includeInactive = false}) => _views.values
      .where((v) =>
          (locId == null || v.member.locationId == locId) &&
          (includeInactive || v.member.active))
      .toList()
    ..sort((a, b) => a.member.name.toLowerCase().compareTo(b.member.name.toLowerCase()));

  Member? memberById(int id) => members.where((m) => m.id == id).firstOrNull;
  List<Subscription> subsOf(int memberId) =>
      subs.where((s) => s.memberId == memberId).toList()..sort((a, b) => b.startDate.compareTo(a.startDate));
  List<Payment> paymentsOf(int memberId) =>
      payments.where((x) => x.memberId == memberId).toList()..sort((a, b) => b.date.compareTo(a.date));
  double paidFor(int subId) =>
      payments.where((x) => x.subscriptionId == subId).fold(0.0, (a, b) => a + b.amount);
  List<Plan> plansFor(int locId, {bool includeArchived = false}) => plans
      .where((x) => x.locationId == locId && (includeArchived || !x.archived))
      .toList()
    ..sort((a, b) => a.durationDays.compareTo(b.durationDays));
  List<Attendance> attendanceOf(int memberId) =>
      attendance.where((a) => a.memberId == memberId).toList();
  List<BodyProgress> bodyOf(int memberId) =>
      body.where((b) => b.memberId == memberId).toList()..sort((a, b) => a.date.compareTo(b.date));

  double collected(int? locId, int fromDay, int toDayExclusive) => payments
      .where((x) =>
          (locId == null || x.locationId == locId) && x.date >= fromDay && x.date < toDayExclusive)
      .fold(0.0, (a, b) => a + b.amount);

  double spent(int? locId, int fromDay, int toDayExclusive) => expenses
      .where((x) =>
          (locId == null || x.locationId == locId) && x.date >= fromDay && x.date < toDayExclusive)
      .fold(0.0, (a, b) => a + b.amount);

  String money(num v) => '${profile?.currency ?? '₹'}${formatIndianNumber(v)}';

  // ------------------------------------------------------------ profile
  Future<void> saveProfile(BusinessProfile prof) async {
    await db.insert('profile', prof.toMap());
    profile = prof;
    notifyListeners();
  }

  /// Copies a picked image into the app documents directory and returns the new path.
  Future<String> storeImage(String sourcePath, String prefix) async {
    final dir = await getApplicationDocumentsDirectory();
    final imgDir = Directory(p.join(dir.path, 'images'));
    if (!imgDir.existsSync()) imgDir.createSync(recursive: true);
    final ext = p.extension(sourcePath).isEmpty ? '.jpg' : p.extension(sourcePath);
    final dest = p.join(imgDir.path, '${prefix}_${DateTime.now().millisecondsSinceEpoch}$ext');
    await File(sourcePath).copy(dest);
    return dest;
  }

  // ------------------------------------------------------------ locations / plans
  Future<int> saveLocation(Location l) async {
    if (l.id == null) {
      final id = await db.insert('locations', l.toMap());
      for (final d in defaultPlans) {
        await db.insert(
            'plans',
            Plan(locationId: id, name: d[0] as String, durationDays: d[1] as int, price: d[2] as double)
                .toMap());
      }
      await _reload();
      if (locations.length == 1) await selectLocation(id);
      return id;
    }
    await db.update('locations', l.toMap());
    await _reload();
    return l.id!;
  }

  Future<bool> deleteLocation(int id) async {
    if (members.any((m) => m.locationId == id) || locations.length <= 1) return false;
    await db.delete('locations', id);
    await db.deleteWhere('plans', 'locationId = ?', [id]);
    await _reload();
    return true;
  }

  Future<void> savePlan(Plan plan) async {
    if (plan.id == null) {
      await db.insert('plans', plan.toMap());
    } else {
      await db.update('plans', plan.toMap());
    }
    await _reload();
  }

  // ------------------------------------------------------------ members
  Future<int> saveMember(Member m) async {
    if (m.id == null) {
      m.memberCode = m.memberCode.isEmpty ? nextMemberCode(members.map((e) => e.memberCode)) : m.memberCode;
      final id = await db.insert('members', m.toMap());
      m.id = id;
      await _reload();
      return id;
    }
    await db.update('members', m.toMap());
    await _reload();
    return m.id!;
  }

  Future<void> deleteMember(int id) async {
    for (final t in ['subscriptions', 'payments', 'attendance', 'pt_packages', 'body_progress']) {
      await db.deleteWhere(t, 'memberId = ?', [id]);
    }
    await db.delete('members', id);
    await _reload();
  }

  Future<void> setMemberActive(Member m, bool active) async {
    m.active = active;
    await db.update('members', m.toMap());
    await _reload();
  }

  Future<void> moveMember(Member m, int newLocationId) async {
    m.locationId = newLocationId;
    await db.update('members', m.toMap());
    await _reload();
  }

  // ------------------------------------------------------------ subscriptions & payments
  String nextReceipt(int locId) {
    final loc = locationById(locId);
    return nextReceiptNo(loc?.name ?? 'GX',
        payments.where((x) => x.locationId == locId).map((x) => x.receiptNo));
  }

  /// Starts a new subscription; optionally ends the current one (upgrade) and records a payment.
  Future<Subscription> startSubscription({
    required Member member,
    required Plan plan,
    required int startDate,
    double? amount,
    double discount = 0,
    double admissionFee = 0,
    double paidNow = 0,
    String mode = 'Cash',
    bool endCurrent = false,
  }) async {
    if (endCurrent) {
      final cur = view(member.id!)?.current;
      if (cur != null) {
        cur.status = subEnded;
        if (cur.endDate > startDate) cur.endDate = startDate;
        await db.update('subscriptions', cur.toMap());
      }
    }
    final s = Subscription(
      memberId: member.id!,
      locationId: member.locationId,
      planId: plan.id,
      planName: plan.name,
      startDate: startDate,
      endDate: planEnd(startDate, plan.durationDays),
      amount: amount ?? plan.price,
      discount: discount,
      admissionFee: admissionFee,
    );
    s.id = await db.insert('subscriptions', s.toMap());
    if (paidNow > 0) {
      await db.insert(
          'payments',
          Payment(
            subscriptionId: s.id,
            memberId: member.id!,
            locationId: member.locationId,
            amount: paidNow,
            date: todayEpoch(),
            mode: mode,
            receiptNo: nextReceipt(member.locationId),
          ).toMap());
    }
    await _reload();
    return s;
  }

  Future<Payment> addPayment({
    required Member member,
    required Subscription? sub,
    required double amount,
    required int date,
    String mode = 'Cash',
    String note = '',
  }) async {
    final pay = Payment(
      subscriptionId: sub?.id,
      memberId: member.id!,
      locationId: member.locationId,
      amount: amount,
      date: date,
      mode: mode,
      receiptNo: nextReceipt(member.locationId),
      note: note,
    );
    pay.id = await db.insert('payments', pay.toMap());
    await _reload();
    return pay;
  }

  Future<void> deletePayment(int id) async {
    await db.delete('payments', id);
    await _reload();
  }

  Future<void> freeze(Subscription s) async {
    s.status = subFrozen;
    s.frozenOn = todayEpoch();
    await db.update('subscriptions', s.toMap());
    await _reload();
  }

  Future<void> unfreeze(Subscription s) async {
    s.endDate = unfreezeEnd(end: s.endDate, frozenOn: s.frozenOn ?? todayEpoch(), today: todayEpoch());
    s.status = subActive;
    s.frozenOn = null;
    await db.update('subscriptions', s.toMap());
    await _reload();
  }

  Future<void> updateSubscription(Subscription s) async {
    await db.update('subscriptions', s.toMap());
    await _reload();
  }

  // ------------------------------------------------------------ attendance
  /// Returns null if checked in, or the time of the recent check-in if a duplicate.
  Future<DateTime?> checkIn(Member m) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final prev = attendance.where((a) => a.memberId == m.id).map((a) => a.timestamp);
    if (isDuplicateCheckin(prev, now)) {
      final last = prev.reduce((a, b) => a > b ? a : b);
      return DateTime.fromMillisecondsSinceEpoch(last);
    }
    await db.insert('attendance',
        Attendance(memberId: m.id!, locationId: m.locationId, timestamp: now).toMap());
    await _reload();
    return null;
  }

  List<Attendance> attendanceOn(int? locId, int day) =>
      attendance.where((a) => (locId == null || a.locationId == locId) && a.day == day).toList();

  // ------------------------------------------------------------ enquiries / expenses / trainers
  Future<void> saveEnquiry(Enquiry e) async {
    if (e.id == null) {
      await db.insert('enquiries', e.toMap());
    } else {
      await db.update('enquiries', e.toMap());
    }
    await _reload();
  }

  Future<void> deleteEnquiry(int id) async {
    await db.delete('enquiries', id);
    await _reload();
  }

  Future<void> saveExpense(Expense e) async {
    if (e.id == null) {
      await db.insert('expenses', e.toMap());
    } else {
      await db.update('expenses', e.toMap());
    }
    await _reload();
  }

  Future<void> deleteExpense(int id) async {
    await db.delete('expenses', id);
    await _reload();
  }

  Future<void> saveTrainer(Trainer t) async {
    if (t.id == null) {
      await db.insert('trainers', t.toMap());
    } else {
      await db.update('trainers', t.toMap());
    }
    await _reload();
  }

  Future<void> deleteTrainer(int id) async {
    await db.delete('trainers', id);
    await db.deleteWhere('pt_packages', 'trainerId = ?', [id]);
    await _reload();
  }

  Future<void> savePt(PtPackage pkg) async {
    if (pkg.id == null) {
      await db.insert('pt_packages', pkg.toMap());
    } else {
      await db.update('pt_packages', pkg.toMap());
    }
    await _reload();
  }

  Future<void> addBody(BodyProgress b) async {
    await db.insert('body_progress', b.toMap());
    await _reload();
  }

  Future<void> deleteBody(int id) async {
    await db.delete('body_progress', id);
    await _reload();
  }

  // ------------------------------------------------------------ bulk
  Future<void> replaceAllData(Map<String, List<Map<String, Object?>>> tables) async {
    await db.replaceAll(tables);
    _selectedLocationId = null;
    await prefs.remove('locationId');
    await _reload();
  }

  /// Imports members; returns number imported.
  Future<int> importMembers(List<ImportRow> rows, int locId, {bool createSubs = true}) async {
    var codes = members.map((e) => e.memberCode).toList();
    var count = 0;
    final locPlans = plansFor(locId);
    for (final r in rows) {
      final code = nextMemberCode(codes);
      codes.add(code);
      final m = Member(
        memberCode: code,
        locationId: locId,
        name: r.name,
        phone: r.phone,
        email: r.email,
        gender: r.gender,
        joinDate: r.joinDate ?? todayEpoch(),
      );
      final id = await db.insert('members', m.toMap());
      count++;
      if (createSubs && r.plan.isNotEmpty) {
        final plan = locPlans.where((x) => x.name.toLowerCase() == r.plan.toLowerCase()).firstOrNull;
        if (plan != null) {
          await db.insert(
              'subscriptions',
              Subscription(
                memberId: id,
                locationId: locId,
                planId: plan.id,
                planName: plan.name,
                startDate: m.joinDate,
                endDate: planEnd(m.joinDate, plan.durationDays),
                amount: plan.price,
              ).toMap());
        }
      }
    }
    await _reload();
    return count;
  }

  /// Summary for the daily notification (all locations).
  ({int overdue, int expiring}) dueSummary() {
    var o = 0, e = 0;
    for (final v in viewsFor(null)) {
      if (v.status == MemberStatus.overdue) o++;
      if (v.status == MemberStatus.expiring) e++;
    }
    return (overdue: o, expiring: e);
  }
}
