import 'package:intl/intl.dart';

import '../logic/calc.dart';

final _dMy = DateFormat('dd MMM yyyy');
final _dM = DateFormat('d MMM');
final _mon = DateFormat('MMM');
final _monY = DateFormat('MMMM yyyy');
final _hm = DateFormat('h:mm a');

String fmtDay(int day) => _dMy.format(fromEpochDay(day));
String fmtDayShort(int day) => _dM.format(fromEpochDay(day));
String fmtMonthShort(int day) => _mon.format(fromEpochDay(day));
String fmtMonthYear(int day) => _monY.format(fromEpochDay(day));
String fmtTime(DateTime t) => _hm.format(t);
String fmtDateTime(int ms) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  return '${_dMy.format(d)}, ${_hm.format(d)}';
}
