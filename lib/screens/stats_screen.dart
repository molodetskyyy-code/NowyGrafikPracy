import 'package:flutter/material.dart';

import '../data/database_service.dart';
import '../l10n/app_strings.dart';
import '../models/app_models.dart';

class StatsScreen extends StatefulWidget {
  final AppLanguage language;
  final bool showMoney;
  final int revision;

  const StatsScreen({
    super.key,
    required this.language,
    required this.showMoney,
    required this.revision,
  });

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  final db = DatabaseService.instance;
  DateTime selected = DateTime.now();
  bool yearMode = false;
  int? employeeFilter;
  List<Employee> employees = [];
  List<WorkShift> shifts = [];
  bool loading = true;

  AppStrings get s => AppStrings(widget.language);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant StatsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.revision != widget.revision) _load();
  }

  Future<void> _load() async {
    if (mounted) setState(() => loading = true);
    final from = yearMode
        ? DateTime(selected.year, 1, 1)
        : DateTime(selected.year, selected.month, 1);
    final to = yearMode
        ? DateTime(selected.year, 12, 31)
        : DateTime(selected.year, selected.month + 1, 0);
    final result = await Future.wait([
      db.getEmployees(),
      db.getShiftsBetween(from, to),
    ]);
    if (!mounted) return;
    setState(() {
      employees = result[0] as List<Employee>;
      shifts = result[1] as List<WorkShift>;
      loading = false;
    });
  }

  String monthName(int month) {
    const pl = ['Sty','Lut','Mar','Kwi','Maj','Cze','Lip','Sie','Wrz','Paź','Lis','Gru'];
    const en = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
    const uk = ['Січ','Лют','Бер','Кві','Тра','Чер','Лип','Сер','Вер','Жов','Лис','Гру'];
    return switch (widget.language) {
      AppLanguage.pl => pl[month - 1],
      AppLanguage.en => en[month - 1],
      AppLanguage.uk => uk[month - 1],
    };
  }

  List<Employee> get filteredEmployees => employeeFilter == null
      ? employees
      : employees.where((e) => e.id == employeeFilter).toList();

  List<WorkShift> shiftsFor(Employee employee) =>
      shifts.where((e) => e.employeeId == employee.id).toList();

  double hours(Employee employee) =>
      shiftsFor(employee).fold(0.0, (sum, shift) => sum + shift.paidHours);

  int days(Employee employee) =>
      shiftsFor(employee).where((shift) => shift.paidHours > 0).length;

  double pay(Employee employee) => shiftsFor(employee).fold(
        0.0,
        (sum, shift) => sum + shift.payAtRate(employee.hourlyRate),
      );

  Future<void> _move(int delta) async {
    selected = yearMode
        ? DateTime(selected.year + delta, selected.month)
        : DateTime(selected.year, selected.month + delta);
    await _load();
  }

  Future<void> _toggleMode(bool toYear) async {
    yearMode = toYear;
    await _load();
  }

  double monthHours(int month) {
    final selectedIds = employeeFilter == null
        ? employees.map((e) => e.id).toSet()
        : {employeeFilter!};
    return shifts
        .where((shift) => shift.date.month == month && selectedIds.contains(shift.employeeId))
        .fold(0.0, (sum, shift) => sum + shift.paidHours);
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());

    final totalHours = filteredEmployees.fold<double>(0, (sum, e) => sum + hours(e));
    final totalDays = filteredEmployees.fold<int>(0, (sum, e) => sum + days(e));
    final totalPay = filteredEmployees.fold<double>(0, (sum, e) => sum + pay(e));

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 18, 14, 24),
        children: [
          Text(s.t('stats'), style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900)),
          const SizedBox(height: 14),
          SegmentedButton<bool>(
            segments: [
              ButtonSegment(value: false, label: Text(s.t('month')), icon: const Icon(Icons.calendar_view_month_outlined)),
              ButtonSegment(value: true, label: Text(s.t('year')), icon: const Icon(Icons.calendar_today_outlined)),
            ],
            selected: {yearMode},
            onSelectionChanged: (value) => _toggleMode(value.first),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Row(
                children: [
                  IconButton(onPressed: () => _move(-1), icon: const Icon(Icons.chevron_left)),
                  Expanded(
                    child: Text(
                      yearMode ? '${selected.year}' : '${monthName(selected.month)} ${selected.year}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
                    ),
                  ),
                  IconButton(onPressed: () => _move(1), icon: const Icon(Icons.chevron_right)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 42,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                FilterChip(label: Text(s.t('all')), selected: employeeFilter == null, onSelected: (_) => setState(() => employeeFilter = null)),
                const SizedBox(width: 8),
                ...employees.expand((e) => [
                      FilterChip(label: Text(e.name), selected: employeeFilter == e.id, onSelected: (_) => setState(() => employeeFilter = e.id)),
                      const SizedBox(width: 8),
                    ]),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _MetricCard(icon: Icons.schedule, label: s.t('paidHours'), value: '${totalHours.toStringAsFixed(1)} ${s.t('hours')}')),
              const SizedBox(width: 10),
              Expanded(child: _MetricCard(icon: Icons.work_outline, label: s.t('paidDays'), value: '$totalDays ${s.t('days')}')),
            ],
          ),
          if (widget.showMoney) ...[
            const SizedBox(height: 10),
            _MetricCard(icon: Icons.payments_outlined, label: s.t('estimatedPay'), value: '${totalPay.toStringAsFixed(2)} PLN', wide: true),
          ],
          const SizedBox(height: 18),
          Text(s.t('summary'), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          ...filteredEmployees.map((employee) {
            final employeeHours = hours(employee);
            return Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: employee.color,
                      child: Text(employee.name.isEmpty ? '?' : employee.name.substring(0, 1).toUpperCase(), style: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF111827))),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(employee.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                          Text('${employeeHours.toStringAsFixed(1)} ${s.t('hours')} • ${days(employee)} ${s.t('days')}', style: const TextStyle(color: Color(0xFF64748B))),
                        ],
                      ),
                    ),
                    if (widget.showMoney)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text('${pay(employee).toStringAsFixed(2)} PLN', style: const TextStyle(fontWeight: FontWeight.w900)),
                          Text('${employee.hourlyRate.toStringAsFixed(2)} PLN/h', style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                        ],
                      ),
                  ],
                ),
              ),
            );
          }),
          if (yearMode) ...[
            const SizedBox(height: 14),
            Text(s.t('yearOverview'), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900)),
            const SizedBox(height: 8),
            _YearBars(monthLabels: List.generate(12, (i) => monthName(i + 1)), values: List.generate(12, (i) => monthHours(i + 1))),
          ],
        ],
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final bool wide;

  const _MetricCard({required this.icon, required this.label, required this.value, this.wide = false});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(color: const Color(0xFFEFF6FF), borderRadius: BorderRadius.circular(14)),
              child: Icon(icon, color: const Color(0xFF2563EB)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                  const SizedBox(height: 2),
                  Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _YearBars extends StatelessWidget {
  final List<String> monthLabels;
  final List<double> values;

  const _YearBars({required this.monthLabels, required this.values});

  @override
  Widget build(BuildContext context) {
    final maxValue = values.fold<double>(0, (max, value) => value > max ? value : max);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: List.generate(12, (i) {
            final fraction = maxValue <= 0 ? 0.0 : values[i] / maxValue;
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  SizedBox(width: 34, child: Text(monthLabels[i], style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700))),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: LinearProgressIndicator(value: fraction, minHeight: 10, backgroundColor: const Color(0xFFF1F5F9)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(width: 52, child: Text(values[i].toStringAsFixed(1), textAlign: TextAlign.right, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700))),
                ],
              ),
            );
          }),
        ),
      ),
    );
  }
}
