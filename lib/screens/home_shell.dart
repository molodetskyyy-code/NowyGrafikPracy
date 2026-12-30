import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import 'excel_screen.dart';
import 'schedule_screen.dart';
import 'settings_screen.dart';
import 'stats_screen.dart';

class HomeShell extends StatefulWidget {
  final AppLanguage language;
  final bool showMoney;
  final ValueChanged<AppLanguage> onLanguageChanged;
  final ValueChanged<bool> onShowMoneyChanged;

  const HomeShell({
    super.key,
    required this.language,
    required this.showMoney,
    required this.onLanguageChanged,
    required this.onShowMoneyChanged,
  });

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int index = 0;
  int revision = 0;

  void dataChanged() => setState(() => revision++);

  @override
  Widget build(BuildContext context) {
    final s = AppStrings(widget.language);
    final destinations = [
      NavigationDestination(
        icon: const Icon(Icons.calendar_month_outlined),
        selectedIcon: const Icon(Icons.calendar_month),
        label: s.t('schedule'),
      ),
      NavigationDestination(
        icon: const Icon(Icons.bar_chart_outlined),
        selectedIcon: const Icon(Icons.bar_chart),
        label: s.t('stats'),
      ),
      NavigationDestination(
        icon: const Icon(Icons.table_view_outlined),
        selectedIcon: const Icon(Icons.table_view),
        label: s.t('excel'),
      ),
      NavigationDestination(
        icon: const Icon(Icons.settings_outlined),
        selectedIcon: const Icon(Icons.settings),
        label: s.t('more'),
      ),
    ];
    final screens = IndexedStack(
      index: index,
      sizing: StackFit.expand,
      children: [
        ScheduleScreen(
          language: widget.language,
          showMoney: widget.showMoney,
          revision: revision,
          onDataChanged: dataChanged,
        ),
        StatsScreen(
          language: widget.language,
          showMoney: widget.showMoney,
          revision: revision,
        ),
        ExcelScreen(language: widget.language, onDataChanged: dataChanged),
        SettingsScreen(
          language: widget.language,
          showMoney: widget.showMoney,
          onLanguageChanged: widget.onLanguageChanged,
          onShowMoneyChanged: widget.onShowMoneyChanged,
          onDataChanged: dataChanged,
        ),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 860;
        return Scaffold(
          body: Row(
            children: [
              if (wide) ...[
                NavigationRail(
                  extended: true,
                  selectedIndex: index,
                  onDestinationSelected: (value) => setState(() => index = value),
                  destinations: destinations.map((destination) {
                    return NavigationRailDestination(
                      icon: destination.icon,
                      selectedIcon: destination.selectedIcon,
                      label: Text(destination.label),
                    );
                  }).toList(),
                ),
                const VerticalDivider(width: 1),
              ],
              Expanded(
                key: const ValueKey('grafik-content'),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1200),
                    child: screens,
                  ),
                ),
              ),
            ],
          ),
          bottomNavigationBar: wide
              ? null
              : NavigationBar(
                  selectedIndex: index,
                  onDestinationSelected: (value) => setState(() => index = value),
                  destinations: destinations,
                ),
        );
      },
    );
  }
}
