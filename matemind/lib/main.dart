import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'feedback/sounds.dart';
import 'screens/home_screen.dart';
import 'settings/settings.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final settings = await AppSettings.load();
  Sounds.init(); // loads in the background; silent until ready
  runApp(MateMindApp(settings: settings));
}

class MateMindApp extends StatefulWidget {
  /// [settings] are the saved settings; tests leave it out to get defaults.
  const MateMindApp({super.key, this.settings});

  final AppSettings? settings;

  @override
  State<MateMindApp> createState() => _MateMindAppState();
}

class _MateMindAppState extends State<MateMindApp> {
  late final AppSettings _settings = widget.settings ?? AppSettings();

  @override
  Widget build(BuildContext context) {
    return SettingsScope(
      settings: _settings,
      child: MaterialApp(
        title: 'MateMind',
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        home: const HomeScreen(),
      ),
    );
  }
}
