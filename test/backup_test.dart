import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymnexus/data/backup.dart';
import 'package:gymnexus/data/models.dart';
import 'package:gymnexus/logic/calc.dart';

const v1Sample = '''
{"app":"GymNexus","version":1,
 "profile":{"name":"Iron Forge Fitness","ownerName":"Kunal","phone":"9822041178","email":"a@b.c","currency":"₹","reminderTemplate":"Hi {name}, pay {due}"},
 "locations":[{"id":1,"name":"Baner","address":"Pune","phone":"","createdAt":1700000000000}],
 "members":[
   {"id":7,"locationId":1,"name":"Priya Kulkarni","phone":"9822000001","altPhone":"","email":"","address":"","gender":"Female","dob":null,"emergencyName":"","emergencyPhone":"","healthNotes":"","join":20242,"active":true},
   {"id":3,"locationId":1,"name":"Amit Joshi","phone":"9822000002","altPhone":"","email":"","address":"","gender":"Male","dob":9000,"emergencyName":"","emergencyPhone":"","healthNotes":"knee","join":20100,"active":false}
 ],
 "plans":[{"id":1,"locationId":1,"name":"Monthly","durationDays":30,"price":1500,"archived":false}],
 "subscriptions":[{"id":11,"memberId":7,"locationId":1,"planId":1,"planName":"Monthly","start":20400,"end":20430,"amount":1500,"discount":100,"status":"ACTIVE","frozenOn":null}],
 "payments":[{"id":21,"subscriptionId":11,"memberId":7,"locationId":1,"amount":1000,"day":20400,"mode":"UPI","receiptNo":"BA-0001","note":""}]
}''';

void main() {
  test('v1 backup maps to v2 tables', () {
    final b = parseBackup(v1Sample);
    expect(b.version, 1);
    expect(b.count('members'), 2);
    final prof = BusinessProfile.fromMap(b.tables['profile']!.single);
    expect(prof.name, 'Iron Forge Fitness');
    expect(prof.dueTemplate, 'Hi {name}, pay {due}');

    final members = b.tables['members']!.map(Member.fromMap).toList();
    // Codes assigned in id order.
    final amit = members.firstWhere((m) => m.id == 3);
    final priya = members.firstWhere((m) => m.id == 7);
    expect(amit.memberCode, 'GNX-0001');
    expect(priya.memberCode, 'GNX-0002');
    expect(priya.joinDate, 20242);
    expect(amit.active, isFalse);
    expect(amit.dob, 9000);

    final sub = Subscription.fromMap(b.tables['subscriptions']!.single);
    expect(sub.startDate, 20400);
    expect(sub.endDate, 20430);
    expect(sub.admissionFee, 0);
    final pay = Payment.fromMap(b.tables['payments']!.single);
    expect(pay.date, 20400);
    expect(pay.mode, 'UPI');
    expect(balanceOf(sub.lite, pay.amount), 400);
  });

  test('v2 round trip and photo paths stripped', () {
    final tables = <String, List<Map<String, Object?>>>{
      'members': [
        Member(id: 1, memberCode: 'GNX-0001', locationId: 1, name: 'A', phone: '9', joinDate: 1, photoPath: '/x.jpg')
            .toMap()
      ],
      'locations': [Location(id: 1, name: 'Baner').toMap()],
    };
    final text = encodeBackup(buildV2Backup(tables, now: DateTime(2026)));
    final doc = jsonDecode(text) as Map<String, dynamic>;
    expect(doc['app'], 'GymNexus');
    expect(doc['version'], 2);
    final b = parseBackup(text);
    expect(b.version, 2);
    expect(b.tables['members']!.single['photoPath'], isNull);
    expect(b.tables['members']!.single['name'], 'A');
    expect(b.count('expenses'), 0);
  });

  test('rejects non-GymNexus files', () {
    expect(() => parseBackup('{"app":"Other","version":1}'), throwsA(isA<BackupFormatException>()));
    expect(() => parseBackup('not json'), throwsA(isA<BackupFormatException>()));
    expect(() => parseBackup('{"app":"GymNexus","version":9}'), throwsA(isA<BackupFormatException>()));
  });

  test('MemberView derives status and part paid', () {
    final m = Member(id: 1, locationId: 1, name: 'A', phone: '9', joinDate: 0);
    final s = Subscription(id: 1, memberId: 1, locationId: 1, planName: 'Monthly', startDate: 100, endDate: 103, amount: 1500);
    final v = MemberView(m, s, 500, 100);
    expect(v.status, MemberStatus.expiring);
    expect(v.partPaid, isTrue);
    expect(v.balance, 1000);
  });
}
