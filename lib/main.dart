import 'package:flutter/material.dart';

import 'data/database_service.dart';
import 'l10n/app_strings.dart';
import 'screens/home_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final database = DatabaseService.instance;
  try {
    await database.initialize();
    final language = languageFromCode(await database.getSetting('language'));
    final showMoney = (await database.getSetting('show_money') ?? '1') == '1';
    runApp(GrafikApp(initialLanguage: language, initialShowMoney: showMoney));
  } catch (error, stackTrace) {
    FlutterError.reportError(FlutterErrorDetails(exception: error, stack: stackTrace));
    runApp(
      const MaterialApp(
        title: 'Grafik+',
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Nie udało się otworzyć bazy grafiku. Sprawdź, czy przeglądarka '
                'zezwala na zapisywanie danych tej strony, a następnie odśwież stronę.',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class GrafikApp extends StatefulWidget {
  final AppLanguage initialLanguage;
  final bool initialShowMoney;

  const GrafikApp({
    super.key,
    required this.initialLanguage,
    required this.initialShowMoney,
  });

  @override
  State<GrafikApp> createState() => _GrafikAppState();
}

class _GrafikAppState extends State<GrafikApp> {
  late AppLanguage language;
  late bool showMoney;

  @override
  void initState() {
    super.initState();
    language = widget.initialLanguage;
    showMoney = widget.initialShowMoney;
  }

  Future<void> changeLanguage(AppLanguage value) async {
    await DatabaseService.instance.setSetting('language', value.code);
    if (!mounted) return;
    setState(() => language = value);
  }

  Future<void> changeShowMoney(bool value) async {
    await DatabaseService.instance.setSetting('show_money', value ? '1' : '0');
    if (!mounted) return;
    setState(() => showMoney = value);
  }

  @override
  Widget build(BuildContext context) {
    const navy = Color(0xFF111827);
    const blue = Color(0xFF2563EB);

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: AppStrings(language).t('appName'),
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: blue,
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: const Color(0xFFF5F7FB),
        appBarTheme: const AppBarTheme(
          backgroundColor: navy,
          foregroundColor: Colors.white,
          centerTitle: false,
          elevation: 0,
        ),
        cardTheme: CardThemeData(
          elevation: 0,
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Color(0xFFE9EDF5)),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFFF8FAFC),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
          ),
        ),
      ),
      home: HomeShell(
        language: language,
        showMoney: showMoney,
        onLanguageChanged: changeLanguage,
        onShowMoneyChanged: changeShowMoney,
      ),
    );
  }
}
