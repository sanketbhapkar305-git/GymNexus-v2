import 'package:material_ui/material_ui.dart';

import 'checkin.dart';
import 'dashboard.dart';
import 'dues.dart';
import 'members.dart';
import 'more.dart';

/// Bottom navigation: Home · Members · Check-in · Dues · More.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  static HomeShellState? of(BuildContext c) => c.findAncestorStateOfType<HomeShellState>();
  @override
  State<HomeShell> createState() => HomeShellState();
}

class HomeShellState extends State<HomeShell> {
  int index = 0;
  String? memberFilter;

  void goMembers([String? filter]) => setState(() {
        memberFilter = filter;
        index = 1;
      });
  void goTab(int i) => setState(() => index = i);

  @override
  Widget build(BuildContext context) {
    final pages = [
      const DashboardScreen(),
      MembersScreen(key: ValueKey(memberFilter), initialFilter: memberFilter),
      CheckinScreen(active: index == 2),
      const DuesScreen(),
      const MoreScreen(),
    ];
    return Scaffold(
      body: IndexedStack(index: index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (i) => setState(() => index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard_rounded), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.groups_rounded), label: 'Members'),
          NavigationDestination(icon: Icon(Icons.qr_code_scanner_rounded), label: 'Check-in'),
          NavigationDestination(icon: Icon(Icons.payments_rounded), label: 'Dues'),
          NavigationDestination(icon: Icon(Icons.grid_view_rounded), label: 'More'),
        ],
      ),
    );
  }
}
