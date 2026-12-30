import 'package:flutter/material.dart';

import '../data/database_service.dart';
import '../l10n/app_strings.dart';

class SettingsScreen extends StatefulWidget {
  final AppLanguage language;
  final bool showMoney;
  final ValueChanged<AppLanguage> onLanguageChanged;
  final ValueChanged<bool> onShowMoneyChanged;
  final VoidCallback onDataChanged;

  const SettingsScreen({
    super.key,
    required this.language,
    required this.showMoney,
    required this.onLanguageChanged,
    required this.onShowMoneyChanged,
    required this.onDataChanged,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool clearing = false;

  AppStrings get s => AppStrings(widget.language);

  Future<void> clearAllSchedules() async {
    final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(s.t('clearAppConfirmTitle')),
            content: Text(s.t('clearAppConfirm')),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(s.t('cancel')),
              ),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: Colors.red),
                onPressed: () => Navigator.pop(context, true),
                child: Text(s.t('clear')),
              ),
            ],
          ),
        ) ??
        false;

    if (!confirmed) return;

    setState(() => clearing = true);
    await DatabaseService.instance.deleteAllShifts();
    widget.onDataChanged();
    if (!mounted) return;
    setState(() => clearing = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(s.t('clearSuccess'))),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 18, 14, 24),
        children: [
          Text(
            s.t('settings'),
            style: Theme.of(context)
                .textTheme
                .headlineSmall
                ?.copyWith(fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 16),
          Text(
            s.t('language'),
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: AppLanguage.values.map((item) {
                return RadioListTile<AppLanguage>(
                  value: item,
                  groupValue: widget.language,
                  onChanged: (value) {
                    if (value != null) widget.onLanguageChanged(value);
                  },
                  title: Text(
                    '${item.flag}  ${item.label}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            s.t('privacy'),
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: SwitchListTile(
              value: widget.showMoney,
              onChanged: widget.onShowMoneyChanged,
              secondary: const Icon(Icons.visibility_outlined),
              title: Text(
                s.t('showMoney'),
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: Text(s.t('showMoneyDesc')),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            s.t('data'),
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(
                    Icons.shield_outlined,
                    color: Color(0xFF2563EB),
                  ),
                  title: Text(
                    s.t('localData'),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text('SQLite • Android / iOS'),
                ),
                const Divider(height: 1),
                ListTile(
                  enabled: !clearing,
                  leading: const Icon(
                    Icons.delete_forever_outlined,
                    color: Colors.red,
                  ),
                  title: Text(
                    s.t('clearApp'),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: Colors.red,
                    ),
                  ),
                  subtitle: Text(s.t('clearAppDesc')),
                  trailing: clearing
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.chevron_right),
                  onTap: clearing ? null : clearAllSchedules,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const Center(
            child: Text(
              'Grafik+ • MVP 2.0',
              style: TextStyle(color: Color(0xFF94A3B8)),
            ),
          ),
        ],
      ),
    );
  }
}
