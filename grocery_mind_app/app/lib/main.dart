import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_scope.dart';
import 'screens/history_screen.dart';
import 'screens/list_screen.dart';
import 'screens/scan_screen.dart';
import 'services/classifier.dart';
import 'state/app_store.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final store = await AppStore.open();
  final classifier = TfliteClassifier.load();
  runApp(GroceryMindApp(store: store, classifier: classifier));
}

class GroceryMindApp extends StatelessWidget {
  const GroceryMindApp({super.key, required this.store, required this.classifier});

  final AppStore store;
  final Future<Classifier> classifier;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      store: store,
      classifier: classifier,
      child: MaterialApp(
        title: 'GroceryMind',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: const HomeShell(),
      ),
    );
  }
}

/// Bottom tabs: Scan, History, List.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, this.initialTab = 0});
  final int initialTab;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  late int _tab = widget.initialTab;

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context).store;
    return Scaffold(
      body: IndexedStack(
        index: _tab,
        children: const [ScanScreen(), HistoryScreen(), ListScreen()],
      ),
      bottomNavigationBar: ListenableBuilder(
        listenable: store,
        builder: (context, _) => NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          destinations: [
            const NavigationDestination(
                icon: Icon(Icons.center_focus_weak), selectedIcon: Icon(Icons.center_focus_strong), label: 'Scan'),
            const NavigationDestination(
                icon: Icon(Icons.history), selectedIcon: Icon(Icons.history_toggle_off), label: 'History'),
            NavigationDestination(
              icon: Badge(
                isLabelVisible: store.openItems > 0,
                label: Text('${store.openItems}'),
                child: const Icon(Icons.checklist_outlined),
              ),
              selectedIcon: const Icon(Icons.checklist),
              label: 'List',
            ),
          ],
        ),
      ),
    );
  }
}
