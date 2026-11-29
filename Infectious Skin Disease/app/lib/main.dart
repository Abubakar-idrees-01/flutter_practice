import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_scope.dart';
import 'screens/check_screen.dart';
import 'screens/history_screen.dart';
import 'screens/learn_screen.dart';
import 'screens/welcome_screen.dart';
import 'services/classifier.dart';
import 'state/app_store.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final store = await AppStore.open();
  final classifier = TfliteClassifier.load();
  runApp(SkinSightApp(store: store, classifier: classifier));
}

class SkinSightApp extends StatelessWidget {
  const SkinSightApp({super.key, required this.store, required this.classifier});

  final AppStore store;
  final Future<Classifier> classifier;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      store: store,
      classifier: classifier,
      child: MaterialApp(
        title: 'SkinSight',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: ListenableBuilder(
          listenable: store,
          builder: (context, _) => store.disclaimerAccepted ? const HomeShell() : const WelcomeScreen(),
        ),
      ),
    );
  }
}

/// Bottom tabs: Check, History, Learn.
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
    return Scaffold(
      body: IndexedStack(
        index: _tab,
        children: const [CheckScreen(), HistoryScreen(), LearnScreen()],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.center_focus_weak), selectedIcon: Icon(Icons.center_focus_strong), label: 'Check'),
          NavigationDestination(icon: Icon(Icons.history), label: 'History'),
          NavigationDestination(
              icon: Icon(Icons.menu_book_outlined), selectedIcon: Icon(Icons.menu_book), label: 'Learn'),
        ],
      ),
    );
  }
}
