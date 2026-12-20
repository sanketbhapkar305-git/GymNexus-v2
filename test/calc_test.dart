import 'package:flutter_test/flutter_test.dart';
import 'package:gymnexus/logic/calc.dart';

void main() {
  const today = 20000;

  group('status', () {
    test('no plan when no subscription', () {
      expect(statusOf(null, today), MemberStatus.noPlan);
    });
    test('active when more than 7 days left', () {
      expect(statusOf(const SubLite(id: 1, start: today - 10, end: today + 20), today), MemberStatus.active);
    });
    test('expiring when 7 or fewer days left (incl. today)', () {
      expect(statusOf(const SubLite(id: 1, start: today - 23, end: today + 7), today), MemberStatus.expiring);
      expect(statusOf(const SubLite(id: 1, start: today - 30, end: today), today), MemberStatus.expiring);
      expect(statusOf(const SubLite(id: 1, start: today - 30, end: today + 8), today), MemberStatus.active);
    });
    test('overdue when end < today', () {
      expect(statusOf(const SubLite(id: 1, start: today - 40, end: today - 1), today), MemberStatus.overdue);
    });
    test('frozen wins over overdue', () {
      expect(statusOf(const SubLite(id: 1, start: today - 40, end: today - 5, status: subFrozen), today),
          MemberStatus.frozen);
    });
    test('current sub = non-ENDED with latest end date', () {
      const subs = [
        SubLite(id: 1, start: 0, end: today + 100, status: subEnded),
        SubLite(id: 2, start: 0, end: today + 10),
        SubLite(id: 3, start: 0, end: today + 5),
      ];
      expect(currentSubOf<SubLite>(subs, (s) => s)!.id, 2);
      expect(currentSubOf<SubLite>(const [SubLite(id: 1, start: 0, end: 1, status: subEnded)], (s) => s), isNull);
    });
  });

  group('balance', () {
    const sub = SubLite(id: 1, start: 0, end: 30, amount: 1500, discount: 200, admissionFee: 500);
    test('amount - discount + admission fee', () {
      expect(payable(sub), 1800);
      expect(balanceOf(sub, 0), 1800);
    });
    test('part payments reduce balance and mark part paid', () {
      expect(balanceOf(sub, 1000), 800);
      expect(isPartPaid(sub, 1000), isTrue);
      expect(isPartPaid(sub, 0), isFalse);
    });
    test('never negative; fully paid is not part paid', () {
      expect(balanceOf(sub, 2000), 0);
      expect(isPartPaid(sub, 1800), isFalse);
    });
  });

  group('freeze / dates', () {
    test('unfreeze extends end by frozen days', () {
      expect(unfreezeEnd(end: 100, frozenOn: 50, today: 60), 110);
      expect(unfreezeEnd(end: 100, frozenOn: 60, today: 60), 100);
    });
    test('renewal starts day after current end', () {
      expect(renewalStart(today + 5, today), today + 6);
      expect(renewalStart(today - 30, today), today);
      expect(renewalStart(null, today), today);
    });
    test('epoch day round trip', () {
      final d = DateTime(2025, 6, 3);
      expect(fromEpochDay(epochDay(d)), d);
      expect(epochDay(DateTime(1970, 1, 2)), 1);
    });
  });

  group('templates', () {
    test('fills all placeholders', () {
      final s = fillTemplate('Hi {name}, {plan} at {gym} ({location}) is {status}. Due {due} by {date}.', {
        'name': 'Rahul',
        'plan': 'Monthly',
        'gym': 'Iron Forge',
        'location': 'Baner',
        'status': 'overdue',
        'due': '₹1,500',
        'date': '24 Dec 2026',
      });
      expect(s, 'Hi Rahul, Monthly at Iron Forge (Baner) is overdue. Due ₹1,500 by 24 Dec 2026.');
    });
    test('unknown placeholders are left intact', () {
      expect(fillTemplate('{name} {x}', {'name': 'A'}), 'A {x}');
    });
  });

  group('codes', () {
    test('receipt numbers follow a per-location sequence', () {
      expect(nextReceiptNo('Baner', []), 'BA-0001');
      expect(nextReceiptNo('Baner', ['BA-0001', 'BA-0009', 'KO-0050', null]), 'BA-0010');
      expect(receiptPrefix('x'), 'XX');
    });
    test('member codes', () {
      expect(nextMemberCode([]), 'GNX-0001');
      expect(nextMemberCode(['GNX-0007', 'GNX-0002', '']), 'GNX-0008');
    });
  });

  group('misc', () {
    test('mobile validation', () {
      expect(isValidMobile('98220 41178'), isTrue);
      expect(isValidMobile('+91 98220 41178'), isTrue);
      expect(isValidMobile('12345'), isFalse);
      expect(waPhone('9822041178'), '919822041178');
    });
    test('indian number format', () {
      expect(formatIndianNumber(184500), '1,84,500');
      expect(formatIndianNumber(999), '999');
      expect(formatIndianNumber(10000000), '1,00,00,000');
    });
    test('bmi, streak, duplicate check-in', () {
      expect(bmi(64, 160)!.toStringAsFixed(1), '25.0');
      expect(attendanceStreak([10, 9, 8, 6], 10), 3);
      expect(attendanceStreak([9, 8], 10), 2);
      expect(isDuplicateCheckin([1000], 1000 + 59 * 60 * 1000), isTrue);
      expect(isDuplicateCheckin([1000], 1000 + 61 * 60 * 1000), isFalse);
    });
    test('initials', () {
      expect(initials('Priya Kulkarni'), 'PK');
      expect(initials('amit'), 'A');
    });
  });

  group('import parsing', () {
    test('CSV with header, skips rows without name/phone', () {
      const csvText = 'Name,Phone,Email,Gender,Join date,Plan\r\n'
          'Rahul Sharma,+91 98220 41178,r@x.com,M,03/06/2025,Monthly\r\n'
          ',9876543210,,,,\r\n'
          'Neha Kale,,,,,\r\n'
          'Sneha D,9123456789,,female,2025-01-15,\r\n';
      final r = parseImportCsv(csvText);
      expect(r.rows.length, 2);
      expect(r.skipped.length, 2);
      expect(r.rows[0].name, 'Rahul Sharma');
      expect(r.rows[0].phone, '9822041178');
      expect(r.rows[0].gender, 'Male');
      expect(r.rows[0].joinDate, epochDay(DateTime(2025, 6, 3)));
      expect(r.rows[0].plan, 'Monthly');
      expect(r.rows[1].gender, 'Female');
      expect(r.rows[1].joinDate, epochDay(DateTime(2025, 1, 15)));
    });
    test('missing required header is reported', () {
      final r = parseImportCsv('Foo,Bar\r\n1,2\r\n');
      expect(r.rows, isEmpty);
      expect(r.skipped.single, contains('Name and Phone'));
    });
    test('table rows from Excel (numeric phone, serial date)', () {
      final r = parseImportTable([
        ['Name', 'Mobile', 'Joining Date'],
        ['Om More', 9822041178, 45811],
      ]);
      expect(r.rows.single.phone, '9822041178');
      expect(r.rows.single.joinDate, epochDay(DateTime(2025, 6, 3)));
    });
  });
}
