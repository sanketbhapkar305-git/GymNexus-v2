// Data models. Dates are stored as epoch days (int), timestamps as epoch ms.
import '../logic/calc.dart';

double _d(Object? v) => v == null ? 0 : (v as num).toDouble();
int? _iN(Object? v) => v == null ? null : (v as num).toInt();
String _s(Object? v) => v?.toString() ?? '';

class BusinessProfile {
  String name;
  String ownerName;
  String phone;
  String email;
  String? logoPath;
  String currency;
  String dueTemplate;
  String expiryTemplate;
  String birthdayTemplate;
  String welcomeTemplate;

  BusinessProfile({
    this.name = '',
    this.ownerName = '',
    this.phone = '',
    this.email = '',
    this.logoPath,
    this.currency = '₹',
    this.dueTemplate = defaultDueTemplate,
    this.expiryTemplate = defaultExpiryTemplate,
    this.birthdayTemplate = defaultBirthdayTemplate,
    this.welcomeTemplate = defaultWelcomeTemplate,
  });

  Map<String, Object?> toMap() => {
        'id': 1,
        'name': name,
        'ownerName': ownerName,
        'phone': phone,
        'email': email,
        'logoPath': logoPath,
        'currency': currency,
        'dueTemplate': dueTemplate,
        'expiryTemplate': expiryTemplate,
        'birthdayTemplate': birthdayTemplate,
        'welcomeTemplate': welcomeTemplate,
      };

  factory BusinessProfile.fromMap(Map<String, Object?> m) => BusinessProfile(
        name: _s(m['name']),
        ownerName: _s(m['ownerName']),
        phone: _s(m['phone']),
        email: _s(m['email']),
        logoPath: m['logoPath'] as String?,
        currency: _s(m['currency']).isEmpty ? '₹' : _s(m['currency']),
        dueTemplate: _s(m['dueTemplate']).isEmpty ? defaultDueTemplate : _s(m['dueTemplate']),
        expiryTemplate:
            _s(m['expiryTemplate']).isEmpty ? defaultExpiryTemplate : _s(m['expiryTemplate']),
        birthdayTemplate:
            _s(m['birthdayTemplate']).isEmpty ? defaultBirthdayTemplate : _s(m['birthdayTemplate']),
        welcomeTemplate:
            _s(m['welcomeTemplate']).isEmpty ? defaultWelcomeTemplate : _s(m['welcomeTemplate']),
      );
}

class Location {
  int? id;
  String name;
  String address;
  String phone;
  int createdAt;
  Location({this.id, required this.name, this.address = '', this.phone = '', int? createdAt})
      : createdAt = createdAt ?? DateTime.now().millisecondsSinceEpoch;
  Map<String, Object?> toMap() =>
      {'id': id, 'name': name, 'address': address, 'phone': phone, 'createdAt': createdAt};
  factory Location.fromMap(Map<String, Object?> m) => Location(
      id: _iN(m['id']),
      name: _s(m['name']),
      address: _s(m['address']),
      phone: _s(m['phone']),
      createdAt: _iN(m['createdAt']));
}

class Member {
  int? id;
  String memberCode;
  int locationId;
  String name;
  String phone;
  String altPhone;
  String email;
  String address;
  String gender;
  int? dob;
  int joinDate;
  String emergencyName;
  String emergencyPhone;
  String healthNotes;
  String? photoPath;
  bool active;

  Member({
    this.id,
    this.memberCode = '',
    required this.locationId,
    required this.name,
    required this.phone,
    this.altPhone = '',
    this.email = '',
    this.address = '',
    this.gender = '',
    this.dob,
    required this.joinDate,
    this.emergencyName = '',
    this.emergencyPhone = '',
    this.healthNotes = '',
    this.photoPath,
    this.active = true,
  });

  Map<String, Object?> toMap() => {
        'id': id,
        'memberCode': memberCode,
        'locationId': locationId,
        'name': name,
        'phone': phone,
        'altPhone': altPhone,
        'email': email,
        'address': address,
        'gender': gender,
        'dob': dob,
        'joinDate': joinDate,
        'emergencyName': emergencyName,
        'emergencyPhone': emergencyPhone,
        'healthNotes': healthNotes,
        'photoPath': photoPath,
        'active': active ? 1 : 0,
      };

  factory Member.fromMap(Map<String, Object?> m) => Member(
        id: _iN(m['id']),
        memberCode: _s(m['memberCode']),
        locationId: _iN(m['locationId']) ?? 0,
        name: _s(m['name']),
        phone: _s(m['phone']),
        altPhone: _s(m['altPhone']),
        email: _s(m['email']),
        address: _s(m['address']),
        gender: _s(m['gender']),
        dob: _iN(m['dob']),
        joinDate: _iN(m['joinDate']) ?? todayEpoch(),
        emergencyName: _s(m['emergencyName']),
        emergencyPhone: _s(m['emergencyPhone']),
        healthNotes: _s(m['healthNotes']),
        photoPath: m['photoPath'] as String?,
        active: (_iN(m['active']) ?? 1) == 1,
      );
}

class Plan {
  int? id;
  int locationId;
  String name;
  int durationDays;
  double price;
  bool archived;
  Plan(
      {this.id,
      required this.locationId,
      required this.name,
      required this.durationDays,
      required this.price,
      this.archived = false});
  Map<String, Object?> toMap() => {
        'id': id,
        'locationId': locationId,
        'name': name,
        'durationDays': durationDays,
        'price': price,
        'archived': archived ? 1 : 0
      };
  factory Plan.fromMap(Map<String, Object?> m) => Plan(
      id: _iN(m['id']),
      locationId: _iN(m['locationId']) ?? 0,
      name: _s(m['name']),
      durationDays: _iN(m['durationDays']) ?? 30,
      price: _d(m['price']),
      archived: (_iN(m['archived']) ?? 0) == 1);
}

class Subscription {
  int? id;
  int memberId;
  int locationId;
  int? planId;
  String planName;
  int startDate;
  int endDate;
  double amount;
  double discount;
  double admissionFee;
  String status;
  int? frozenOn;

  Subscription({
    this.id,
    required this.memberId,
    required this.locationId,
    this.planId,
    required this.planName,
    required this.startDate,
    required this.endDate,
    required this.amount,
    this.discount = 0,
    this.admissionFee = 0,
    this.status = subActive,
    this.frozenOn,
  });

  SubLite get lite => SubLite(
      id: id ?? 0,
      start: startDate,
      end: endDate,
      amount: amount,
      discount: discount,
      admissionFee: admissionFee,
      status: status,
      frozenOn: frozenOn);

  double get payableAmount => payable(lite);

  Map<String, Object?> toMap() => {
        'id': id,
        'memberId': memberId,
        'locationId': locationId,
        'planId': planId,
        'planName': planName,
        'startDate': startDate,
        'endDate': endDate,
        'amount': amount,
        'discount': discount,
        'admissionFee': admissionFee,
        'status': status,
        'frozenOn': frozenOn,
      };

  factory Subscription.fromMap(Map<String, Object?> m) => Subscription(
        id: _iN(m['id']),
        memberId: _iN(m['memberId']) ?? 0,
        locationId: _iN(m['locationId']) ?? 0,
        planId: _iN(m['planId']),
        planName: _s(m['planName']),
        startDate: _iN(m['startDate']) ?? 0,
        endDate: _iN(m['endDate']) ?? 0,
        amount: _d(m['amount']),
        discount: _d(m['discount']),
        admissionFee: _d(m['admissionFee']),
        status: _s(m['status']).isEmpty ? subActive : _s(m['status']),
        frozenOn: _iN(m['frozenOn']),
      );
}

class Payment {
  int? id;
  int? subscriptionId;
  int memberId;
  int locationId;
  double amount;
  int date;
  String mode;
  String receiptNo;
  String note;
  Payment(
      {this.id,
      this.subscriptionId,
      required this.memberId,
      required this.locationId,
      required this.amount,
      required this.date,
      this.mode = 'Cash',
      this.receiptNo = '',
      this.note = ''});
  Map<String, Object?> toMap() => {
        'id': id,
        'subscriptionId': subscriptionId,
        'memberId': memberId,
        'locationId': locationId,
        'amount': amount,
        'date': date,
        'mode': mode,
        'receiptNo': receiptNo,
        'note': note
      };
  factory Payment.fromMap(Map<String, Object?> m) => Payment(
      id: _iN(m['id']),
      subscriptionId: _iN(m['subscriptionId']),
      memberId: _iN(m['memberId']) ?? 0,
      locationId: _iN(m['locationId']) ?? 0,
      amount: _d(m['amount']),
      date: _iN(m['date']) ?? 0,
      mode: _s(m['mode']).isEmpty ? 'Cash' : _s(m['mode']),
      receiptNo: _s(m['receiptNo']),
      note: _s(m['note']));
}

class Attendance {
  int? id;
  int memberId;
  int locationId;
  int timestamp;
  Attendance({this.id, required this.memberId, required this.locationId, required this.timestamp});
  Map<String, Object?> toMap() =>
      {'id': id, 'memberId': memberId, 'locationId': locationId, 'timestamp': timestamp};
  factory Attendance.fromMap(Map<String, Object?> m) => Attendance(
      id: _iN(m['id']),
      memberId: _iN(m['memberId']) ?? 0,
      locationId: _iN(m['locationId']) ?? 0,
      timestamp: _iN(m['timestamp']) ?? 0);
  int get day => epochDay(DateTime.fromMillisecondsSinceEpoch(timestamp));
}

const enquiryStatuses = ['New', 'Follow-up', 'Trial', 'Converted', 'Lost'];
const enquirySources = ['Walk-in', 'Phone', 'Instagram', 'Facebook', 'Referral', 'Google', 'Other'];

class Enquiry {
  int? id;
  int locationId;
  String name;
  String phone;
  String source;
  String interest;
  String status;
  int? followUpDate;
  int? trialDateTime;
  String notes;
  int createdAt;
  Enquiry(
      {this.id,
      required this.locationId,
      required this.name,
      required this.phone,
      this.source = 'Walk-in',
      this.interest = '',
      this.status = 'New',
      this.followUpDate,
      this.trialDateTime,
      this.notes = '',
      int? createdAt})
      : createdAt = createdAt ?? todayEpoch();
  Map<String, Object?> toMap() => {
        'id': id,
        'locationId': locationId,
        'name': name,
        'phone': phone,
        'source': source,
        'interest': interest,
        'status': status,
        'followUpDate': followUpDate,
        'trialDateTime': trialDateTime,
        'notes': notes,
        'createdAt': createdAt
      };
  factory Enquiry.fromMap(Map<String, Object?> m) => Enquiry(
      id: _iN(m['id']),
      locationId: _iN(m['locationId']) ?? 0,
      name: _s(m['name']),
      phone: _s(m['phone']),
      source: _s(m['source']),
      interest: _s(m['interest']),
      status: _s(m['status']).isEmpty ? 'New' : _s(m['status']),
      followUpDate: _iN(m['followUpDate']),
      trialDateTime: _iN(m['trialDateTime']),
      notes: _s(m['notes']),
      createdAt: _iN(m['createdAt']));
}

const expenseCategories = [
  'Rent',
  'Salaries',
  'Electricity',
  'Maintenance',
  'Equipment',
  'Marketing',
  'Other'
];
const paymentModes = ['Cash', 'UPI', 'Card', 'Bank'];

class Expense {
  int? id;
  int locationId;
  String category;
  double amount;
  int date;
  String mode;
  String note;
  Expense(
      {this.id,
      required this.locationId,
      required this.category,
      required this.amount,
      required this.date,
      this.mode = 'Cash',
      this.note = ''});
  Map<String, Object?> toMap() => {
        'id': id,
        'locationId': locationId,
        'category': category,
        'amount': amount,
        'date': date,
        'mode': mode,
        'note': note
      };
  factory Expense.fromMap(Map<String, Object?> m) => Expense(
      id: _iN(m['id']),
      locationId: _iN(m['locationId']) ?? 0,
      category: _s(m['category']),
      amount: _d(m['amount']),
      date: _iN(m['date']) ?? 0,
      mode: _s(m['mode']),
      note: _s(m['note']));
}

class Trainer {
  int? id;
  int locationId;
  String name;
  String phone;
  String specialty;
  Trainer(
      {this.id, required this.locationId, required this.name, this.phone = '', this.specialty = ''});
  Map<String, Object?> toMap() =>
      {'id': id, 'locationId': locationId, 'name': name, 'phone': phone, 'specialty': specialty};
  factory Trainer.fromMap(Map<String, Object?> m) => Trainer(
      id: _iN(m['id']),
      locationId: _iN(m['locationId']) ?? 0,
      name: _s(m['name']),
      phone: _s(m['phone']),
      specialty: _s(m['specialty']));
}

class PtPackage {
  int? id;
  int memberId;
  int trainerId;
  int sessionsTotal;
  int sessionsUsed;
  double price;
  int startDate;
  int endDate;
  PtPackage(
      {this.id,
      required this.memberId,
      required this.trainerId,
      required this.sessionsTotal,
      this.sessionsUsed = 0,
      required this.price,
      required this.startDate,
      required this.endDate});
  Map<String, Object?> toMap() => {
        'id': id,
        'memberId': memberId,
        'trainerId': trainerId,
        'sessionsTotal': sessionsTotal,
        'sessionsUsed': sessionsUsed,
        'price': price,
        'startDate': startDate,
        'endDate': endDate
      };
  factory PtPackage.fromMap(Map<String, Object?> m) => PtPackage(
      id: _iN(m['id']),
      memberId: _iN(m['memberId']) ?? 0,
      trainerId: _iN(m['trainerId']) ?? 0,
      sessionsTotal: _iN(m['sessionsTotal']) ?? 0,
      sessionsUsed: _iN(m['sessionsUsed']) ?? 0,
      price: _d(m['price']),
      startDate: _iN(m['startDate']) ?? 0,
      endDate: _iN(m['endDate']) ?? 0);
}

class BodyProgress {
  int? id;
  int memberId;
  int date;
  double weightKg;
  double? heightCm;
  double? bodyFat;
  String note;
  BodyProgress(
      {this.id,
      required this.memberId,
      required this.date,
      required this.weightKg,
      this.heightCm,
      this.bodyFat,
      this.note = ''});
  double? get bmiValue => bmi(weightKg, heightCm);
  Map<String, Object?> toMap() => {
        'id': id,
        'memberId': memberId,
        'date': date,
        'weightKg': weightKg,
        'heightCm': heightCm,
        'bodyFat': bodyFat,
        'note': note
      };
  factory BodyProgress.fromMap(Map<String, Object?> m) => BodyProgress(
      id: _iN(m['id']),
      memberId: _iN(m['memberId']) ?? 0,
      date: _iN(m['date']) ?? 0,
      weightKg: _d(m['weightKg']),
      heightCm: m['heightCm'] == null ? null : _d(m['heightCm']),
      bodyFat: m['bodyFat'] == null ? null : _d(m['bodyFat']),
      note: _s(m['note']));
}

/// A member with derived subscription/payment state (computed in memory).
class MemberView {
  final Member member;
  final Subscription? current;
  final double paidOnCurrent;
  final MemberStatus status;
  final int today;
  MemberView(this.member, this.current, this.paidOnCurrent, this.today)
      : status = statusOf(current?.lite, today);

  double get balance => current == null ? 0 : balanceOf(current!.lite, paidOnCurrent);
  bool get partPaid => current != null && balance > 0 && paidOnCurrent > 0;
  int get daysLeft => current == null ? 0 : current!.endDate - today;
  bool get hasDue => balance > 0;

  /// Amount shown as "due" on reminder lists: balance, or plan price for an expired plan fully paid.
  double get dueAmount =>
      status == MemberStatus.overdue && balance == 0 ? (current?.amount ?? 0) : balance;
}
