import 'package:flutter_test/flutter_test.dart';
import 'package:gymnexus/logic/calc.dart';
import 'package:gymnexus/ui/theme.dart';
import 'package:gymnexus/ui/widgets/common.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('Save button is always enabled and fires on tap', (tester) async {
    var taps = 0;
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.light),
      home: Scaffold(
        body: const SizedBox(),
        bottomNavigationBar: SaveBar(label: 'Save member', onPressed: () => taps++),
      ),
    ));
    final btn = tester.widget<FilledButton>(find.byWidgetPredicate((w) => w is FilledButton));
    expect(btn.onPressed, isNotNull);
    await tester.tap(find.text('Save member'));
    expect(taps, 1);
  });

  testWidgets('Status chips show mockup labels', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.light),
      home: const Scaffold(
        body: Column(children: [
          StatusChip(MemberStatus.active),
          StatusChip(MemberStatus.overdue),
          StatusChip(MemberStatus.active, partPaid: true),
          StatusChip(MemberStatus.frozen),
          StatusChip(MemberStatus.noPlan),
        ]),
      ),
    ));
    for (final t in ['Active', 'Overdue', 'Part paid', 'Frozen', 'No plan']) {
      expect(find.text(t), findsOneWidget);
    }
  });
}
