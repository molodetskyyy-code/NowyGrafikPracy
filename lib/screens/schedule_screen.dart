import 'package:flutter/material.dart';

import '../data/database_service.dart';
import '../l10n/app_strings.dart';
import '../models/app_models.dart';

class ScheduleScreen extends StatefulWidget {
  final AppLanguage language;
  final bool showMoney;
  final int revision;
  final VoidCallback onDataChanged;

  const ScheduleScreen({
    super.key,
    required this.language,
    required this.showMoney,
    required this.revision,
    required this.onDataChanged,
  });

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  final db = DatabaseService.instance;

  DateTime selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);
  List<Employee> employees = [];
  List<WorkShift> shifts = [];
  int? employeeFilter;
  bool loading = true;

  bool selectionMode = false;
  final Set<String> selectedDateKeys = {};

  AppStrings get s => AppStrings(widget.language);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant ScheduleScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.revision != widget.revision) _load();
  }

  Future<void> _load() async {
    if (mounted) setState(() => loading = true);
    final first = DateTime(selectedMonth.year, selectedMonth.month, 1);
    final last = DateTime(selectedMonth.year, selectedMonth.month + 1, 0);
    final result = await Future.wait([
      db.getEmployees(),
      db.getShiftsBetween(first, last),
    ]);
    if (!mounted) return;
    setState(() {
      employees = result[0] as List<Employee>;
      shifts = result[1] as List<WorkShift>;
      loading = false;
    });
  }

  int get daysInMonth =>
      DateTime(selectedMonth.year, selectedMonth.month + 1, 0).day;

  List<Employee> get visibleEmployees => employeeFilter == null
      ? employees
      : employees.where((e) => e.id == employeeFilter).toList();

  WorkShift? shiftFor(int employeeId, DateTime date) {
    final key = formatIsoDate(date);
    for (final shift in shifts) {
      if (shift.employeeId == employeeId && formatIsoDate(shift.date) == key) {
        return shift;
      }
    }
    return null;
  }

  double monthHours(Employee employee) => shifts
      .where((e) => e.employeeId == employee.id)
      .fold(0.0, (sum, e) => sum + e.hours);

  double monthPay(Employee employee) =>
      monthHours(employee) * employee.hourlyRate;

  Color accent(Employee employee) {
    final hsl = HSLColor.fromColor(employee.color);
    return hsl.withSaturation(0.65).withLightness(0.42).toColor();
  }

  String monthName(int month) {
    const pl = [
      'Styczeń', 'Luty', 'Marzec', 'Kwiecień', 'Maj', 'Czerwiec',
      'Lipiec', 'Sierpień', 'Wrzesień', 'Październik', 'Listopad', 'Grudzień'
    ];
    const en = [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December'
    ];
    const uk = [
      'Січень', 'Лютий', 'Березень', 'Квітень', 'Травень', 'Червень',
      'Липень', 'Серпень', 'Вересень', 'Жовтень', 'Листопад', 'Грудень'
    ];
    return switch (widget.language) {
      AppLanguage.pl => pl[month - 1],
      AppLanguage.en => en[month - 1],
      AppLanguage.uk => uk[month - 1],
    };
  }

  String weekday(DateTime date) {
    const pl = ['Pn', 'Wt', 'Śr', 'Cz', 'Pt', 'Sb', 'Nd'];
    const en = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const uk = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Нд'];
    return switch (widget.language) {
      AppLanguage.pl => pl[date.weekday - 1],
      AppLanguage.en => en[date.weekday - 1],
      AppLanguage.uk => uk[date.weekday - 1],
    };
  }

  String kindLabel(ShiftKind kind) => switch (kind) {
        ShiftKind.work => s.t('work'),
        ShiftKind.dayOff => s.t('dayOff'),
        ShiftKind.vacation => s.t('vacation'),
        ShiftKind.sick => s.t('sick'),
        ShiftKind.other => s.t('other'),
      };

  Color kindColor(ShiftKind kind, Employee employee) => switch (kind) {
        ShiftKind.work => accent(employee),
        ShiftKind.dayOff => const Color(0xFF64748B),
        ShiftKind.vacation => const Color(0xFF7C3AED),
        ShiftKind.sick => const Color(0xFFE11D48),
        ShiftKind.other => const Color(0xFFF59E0B),
      };

  String notePriorityLabel(NotePriority priority) => switch (priority) {
        NotePriority.none => s.t('note'),
        NotePriority.low => s.t('noteLow'),
        NotePriority.normal => s.t('noteNormal'),
        NotePriority.high => s.t('noteHigh'),
        NotePriority.urgent => s.t('noteUrgent'),
      };

  Color notePriorityColor(NotePriority priority) => switch (priority) {
        NotePriority.none => const Color(0xFF64748B),
        NotePriority.low => const Color(0xFF0284C7),
        NotePriority.normal => const Color(0xFF7C3AED),
        NotePriority.high => const Color(0xFFF59E0B),
        NotePriority.urgent => const Color(0xFFDC2626),
      };

  void _stopSelection() {
    selectionMode = false;
    selectedDateKeys.clear();
  }

  void _toggleSelectedDate(DateTime date) {
    final key = formatIsoDate(date);
    setState(() {
      if (!selectedDateKeys.add(key)) selectedDateKeys.remove(key);
    });
  }

  bool _isSelected(DateTime date) =>
      selectedDateKeys.contains(formatIsoDate(date));

  Future<void> previousMonth() async {
    setState(_stopSelection);
    selectedMonth = DateTime(selectedMonth.year, selectedMonth.month - 1);
    await _load();
  }

  Future<void> nextMonth() async {
    setState(_stopSelection);
    selectedMonth = DateTime(selectedMonth.year, selectedMonth.month + 1);
    await _load();
  }

  Future<void> chooseMonth() async {
    var tempMonth = selectedMonth.month;
    var tempYear = selectedMonth.year;
    final result = await showModalBottomSheet<DateTime>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) {
        return StatefulBuilder(builder: (context, setModalState) {
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          s.t('selectPeriod'),
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ),
                      IconButton(
                        onPressed: () => setModalState(() => tempYear--),
                        icon: const Icon(Icons.chevron_left),
                      ),
                      Text(
                        '$tempYear',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 17,
                        ),
                      ),
                      IconButton(
                        onPressed: () => setModalState(() => tempYear++),
                        icon: const Icon(Icons.chevron_right),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      childAspectRatio: 2.2,
                      crossAxisSpacing: 8,
                      mainAxisSpacing: 8,
                    ),
                    itemCount: 12,
                    itemBuilder: (context, i) {
                      final month = i + 1;
                      return ChoiceChip(
                        selected: tempMonth == month,
                        label: Text(
                          monthName(month),
                          overflow: TextOverflow.ellipsis,
                        ),
                        onSelected: (_) =>
                            setModalState(() => tempMonth = month),
                      );
                    },
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () => Navigator.pop(
                        context,
                        DateTime(tempYear, tempMonth),
                      ),
                      child: Text(s.t('save')),
                    ),
                  ),
                ],
              ),
            ),
          );
        });
      },
    );

    if (result != null) {
      setState(_stopSelection);
      selectedMonth = result;
      await _load();
    }
  }

  Future<bool> _confirm(String title, String message) async {
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(title),
            content: Text(message),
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
  }

  Future<void> clearCurrentMonth() async {
    final confirmed = await _confirm(
      s.t('clearMonth'),
      '${s.t('clearMonthConfirm')} ${monthName(selectedMonth.month)} ${selectedMonth.year}?',
    );
    if (!confirmed) return;
    await db.deleteShiftsForMonth(selectedMonth);
    setState(_stopSelection);
    await _load();
    widget.onDataChanged();
  }

  Future<void> editEmployee(Employee employee) async {
    final name = TextEditingController(text: employee.name);
    final rate =
        TextEditingController(text: employee.hourlyRate.toStringAsFixed(2));

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              s.t('editEmployee'),
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: name,
              decoration: InputDecoration(labelText: s.t('name')),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: rate,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: s.t('rate'),
                suffixText: 'PLN/h',
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () async {
                  final parsed =
                      double.tryParse(rate.text.replaceAll(',', '.'));
                  employee.name = name.text.trim().isEmpty
                      ? employee.name
                      : name.text.trim();
                  if (parsed != null) employee.hourlyRate = parsed;
                  await db.updateEmployee(employee);
                  if (context.mounted) Navigator.pop(context, true);
                },
                child: Text(s.t('save')),
              ),
            ),
          ],
        ),
      ),
    );

    name.dispose();
    rate.dispose();
    if (saved == true) {
      await _load();
      widget.onDataChanged();
    }
  }

  Future<_ShiftEditorResult?> _showShiftEditor({
    required String title,
    WorkShift? existing,
    bool showDelete = false,
    bool showRepeat = false,
  }) async {
    var kind = existing?.kind ?? ShiftKind.work;
    var start = existing?.startMinutes ?? 9 * 60;
    var end = existing?.endMinutes ?? 17 * 60;
    var breakMinutes = existing?.breakMinutes ?? 0;
    var priority = existing?.notePriority ?? NotePriority.none;
    var repeatWeekly = false;
    final note = TextEditingController(text: existing?.note ?? '');

    final result = await showModalBottomSheet<_ShiftEditorResult>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) {
        return StatefulBuilder(builder: (context, setModalState) {
          final hasHours = kind == ShiftKind.work || kind == ShiftKind.other;
          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              0,
              20,
              20 + MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: ShiftKind.values.map((value) {
                      return ChoiceChip(
                        selected: kind == value,
                        label: Text(kindLabel(value)),
                        onSelected: (_) =>
                            setModalState(() => kind = value),
                      );
                    }).toList(),
                  ),
                  if (hasHours) ...[
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: _TimeButton(
                            label: s.t('from'),
                            value: start,
                            onTap: () async {
                              final picked = await showTimePicker(
                                context: context,
                                initialTime: minutesToTimeOfDay(start),
                              );
                              if (picked != null) {
                                setModalState(
                                  () => start = timeOfDayToMinutes(picked),
                                );
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _TimeButton(
                            label: s.t('to'),
                            value: end,
                            onTap: () async {
                              final picked = await showTimePicker(
                                context: context,
                                initialTime: minutesToTimeOfDay(end),
                              );
                              if (picked != null) {
                                setModalState(
                                  () => end = timeOfDayToMinutes(picked),
                                );
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<int>(
                      initialValue: breakMinutes,
                      decoration: InputDecoration(labelText: s.t('break')),
                      items: [0, 15, 30, 45, 60, 90]
                          .map(
                            (value) => DropdownMenuItem(
                              value: value,
                              child: Text('$value ${s.t('minutes')}'),
                            ),
                          )
                          .toList(),
                      onChanged: (value) => setModalState(
                        () => breakMinutes = value ?? 0,
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  DropdownButtonFormField<NotePriority>(
                    initialValue: priority,
                    decoration:
                        InputDecoration(labelText: s.t('notePriority')),
                    items: NotePriority.values
                        .map(
                          (value) => DropdownMenuItem(
                            value: value,
                            child: Row(
                              children: [
                                Icon(
                                  Icons.flag_rounded,
                                  size: 16,
                                  color: notePriorityColor(value),
                                ),
                                const SizedBox(width: 8),
                                Text(notePriorityLabel(value)),
                              ],
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (value) => setModalState(
                      () => priority = value ?? NotePriority.none,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: note,
                    minLines: 2,
                    maxLines: 5,
                    decoration:
                        InputDecoration(labelText: s.t('noteDescription')),
                  ),
                  if (showRepeat) ...[
                    const SizedBox(height: 4),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: repeatWeekly,
                      title: Text(s.t('repeatWeekly')),
                      onChanged: (value) => setModalState(
                        () => repeatWeekly = value ?? false,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      if (showDelete && existing != null)
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => Navigator.pop(
                              context,
                              const _ShiftEditorResult.delete(),
                            ),
                            icon: const Icon(Icons.delete_outline),
                            label: Text(s.t('delete')),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.red,
                            ),
                          ),
                        ),
                      if (showDelete && existing != null)
                        const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: FilledButton.icon(
                          onPressed: () => Navigator.pop(
                            context,
                            _ShiftEditorResult.save(
                              kind: kind,
                              startMinutes: start,
                              endMinutes: end,
                              breakMinutes: breakMinutes,
                              notePriority: priority,
                              note: note.text.trim(),
                              repeatWeekly: repeatWeekly,
                            ),
                          ),
                          icon: const Icon(Icons.check),
                          label: Text(s.t('save')),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        });
      },
    );

    note.dispose();
    return result;
  }

  Future<void> editShift(Employee employee, DateTime date) async {
    final existing = shiftFor(employee.id, date);
    final result = await _showShiftEditor(
      title: '${employee.name} • ${date.day}.${date.month}.${date.year}',
      existing: existing,
      showDelete: true,
      showRepeat: true,
    );
    if (result == null) return;

    if (result.delete) {
      await db.deleteShift(employee.id, date);
    } else {
      final base = WorkShift(
        employeeId: employee.id,
        date: date,
        startMinutes: result.startMinutes,
        endMinutes: result.endMinutes,
        breakMinutes: result.breakMinutes,
        kind: result.kind,
        note: result.note,
        notePriority: result.notePriority,
      );
      await db.upsertShift(base);

      if (result.repeatWeekly) {
        var next = date.add(const Duration(days: 7));
        while (next.month == selectedMonth.month &&
            next.year == selectedMonth.year) {
          await db.upsertShift(base.copyWith(date: next));
          next = next.add(const Duration(days: 7));
        }
      }
    }

    await _load();
    widget.onDataChanged();
  }

  Future<void> applyToSelectedDates() async {
    if (employeeFilter == null || selectedDateKeys.isEmpty) return;
    final employee = employees.firstWhere((e) => e.id == employeeFilter);
    final dates = selectedDateKeys.map(DateTime.parse).toList()..sort();
    final firstExisting = shiftFor(employee.id, dates.first);

    final result = await _showShiftEditor(
      title: '${employee.name} • ${dates.length} ${s.t('selectedDatesShort')}',
      existing: firstExisting,
      showDelete: false,
      showRepeat: false,
    );
    if (result == null || result.delete) return;

    for (final date in dates) {
      await db.upsertShift(
        WorkShift(
          employeeId: employee.id,
          date: date,
          startMinutes: result.startMinutes,
          endMinutes: result.endMinutes,
          breakMinutes: result.breakMinutes,
          kind: result.kind,
          note: result.note,
          notePriority: result.notePriority,
        ),
      );
    }

    setState(_stopSelection);
    await _load();
    widget.onDataChanged();
  }

  Future<void> deleteSelectedDates() async {
    if (employeeFilter == null || selectedDateKeys.isEmpty) return;
    final confirmed = await _confirm(
      s.t('deleteSelected'),
      '${s.t('deleteSelectedConfirm')} ${selectedDateKeys.length}?',
    );
    if (!confirmed) return;

    final dates = selectedDateKeys.map(DateTime.parse).toList();
    for (final date in dates) {
      await db.deleteShift(employeeFilter!, date);
    }

    setState(_stopSelection);
    await _load();
    widget.onDataChanged();
  }

  Widget employeeHeader(Employee employee) {
    final color = accent(employee);
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: selectionMode ? null : () => editEmployee(employee),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 5),
            decoration: BoxDecoration(
              color: employee.color,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                CircleAvatar(
                  radius: 17,
                  backgroundColor: color,
                  foregroundColor: Colors.white,
                  child: Text(
                    employee.name.isEmpty
                        ? '?'
                        : employee.name.substring(0, 1).toUpperCase(),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  employee.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  '${monthHours(employee).toStringAsFixed(1)} ${s.t('hours')}',
                  style: const TextStyle(
                    fontSize: 10,
                    color: Color(0xFF475569),
                  ),
                ),
                if (widget.showMoney)
                  Text(
                    '${monthPay(employee).toStringAsFixed(0)} PLN',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: color,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget shiftCell(Employee employee, DateTime date) {
    final shift = shiftFor(employee.id, date);
    final selected = selectionMode && _isSelected(date);

    if (shift == null) {
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.all(3),
          child: InkWell(
            onTap: selectionMode
                ? () => _toggleSelectedDate(date)
                : () => editShift(employee, date),
            borderRadius: BorderRadius.circular(10),
            child: Container(
              height: 60,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected ? const Color(0xFFDBEAFE) : Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: selected
                      ? const Color(0xFF2563EB)
                      : const Color(0xFFE6EAF1),
                  width: selected ? 2 : 1,
                ),
              ),
              child: Icon(
                selected ? Icons.check_circle : Icons.add,
                size: 17,
                color: selected
                    ? const Color(0xFF2563EB)
                    : const Color(0xFF94A3B8),
              ),
            ),
          ),
        ),
      );
    }

    final color = kindColor(shift.kind, employee);
    final hasHours = shift.kind == ShiftKind.work || shift.kind == ShiftKind.other;
    final hasNote = shift.note.trim().isNotEmpty ||
        shift.notePriority != NotePriority.none;
    final noteColor = notePriorityColor(shift.notePriority);

    return Expanded(
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: InkWell(
          onTap: selectionMode
              ? () => _toggleSelectedDate(date)
              : () => editShift(employee, date),
          borderRadius: BorderRadius.circular(10),
          child: Container(
            height: 60,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(
              color: selected
                  ? const Color(0xFFDBEAFE)
                  : color.withAlpha(26),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: selected
                    ? const Color(0xFF2563EB)
                    : color.withAlpha(56),
                width: selected ? 2 : 1,
              ),
            ),
            child: Stack(
              children: [
                if (hasNote)
                  Positioned(
                    left: 0,
                    top: 3,
                    child: Icon(
                      Icons.flag_rounded,
                      size: 11,
                      color: noteColor,
                    ),
                  ),
                Center(
                  child: hasHours
                      ? Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              '${formatMinutes(shift.startMinutes)}–${formatMinutes(shift.endMinutes)}',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: color,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              '${shift.hours.toStringAsFixed(1)} h',
                              style: const TextStyle(
                                fontSize: 9,
                                color: Color(0xFF64748B),
                              ),
                            ),
                            if (hasNote)
                              Text(
                                notePriorityLabel(shift.notePriority),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 8,
                                  fontWeight: FontWeight.w800,
                                  color: noteColor,
                                ),
                              ),
                          ],
                        )
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              kindLabel(shift.kind),
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: color,
                              ),
                            ),
                            if (hasNote)
                              Text(
                                notePriorityLabel(shift.notePriority),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 8,
                                  fontWeight: FontWeight.w800,
                                  color: noteColor,
                                ),
                              ),
                          ],
                        ),
                ),
                if (selected)
                  const Positioned(
                    right: 0,
                    top: 3,
                    child: Icon(
                      Icons.check_circle,
                      size: 14,
                      color: Color(0xFF2563EB),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _selectionBar() {
    if (employeeFilter == null) return const SizedBox.shrink();

    if (!selectionMode) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 7),
        child: SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: () => setState(() {
              selectionMode = true;
              selectedDateKeys.clear();
            }),
            icon: const Icon(Icons.library_add_check_outlined),
            label: Text(s.t('selectDates')),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 7),
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '${s.t('selected')}: ${selectedDateKeys.length}',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              FilledButton.icon(
                onPressed:
                    selectedDateKeys.isEmpty ? null : applyToSelectedDates,
                icon: const Icon(Icons.schedule),
                label: Text(s.t('setHours')),
              ),
              OutlinedButton.icon(
                onPressed:
                    selectedDateKeys.isEmpty ? null : deleteSelectedDates,
                icon: const Icon(Icons.delete_outline),
                label: Text(s.t('deleteSelected')),
                style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
              ),
              TextButton(
                onPressed: () => setState(_stopSelection),
                child: Text(s.t('cancel')),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());

    final current = DateTime.now();
    final visible = visibleEmployees;

    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 16, 14, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    s.t('appName'),
                    style: Theme.of(context)
                        .textTheme
                        .headlineSmall
                        ?.copyWith(
                          fontWeight: FontWeight.w900,
                          color: const Color(0xFF111827),
                        ),
                  ),
                ),
                IconButton(
                  onPressed: () async {
                    setState(_stopSelection);
                    selectedMonth = DateTime(current.year, current.month);
                    await _load();
                  },
                  icon: const Icon(Icons.today_outlined),
                  tooltip: s.t('today'),
                ),
                PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value == 'clearMonth') clearCurrentMonth();
                  },
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      value: 'clearMonth',
                      child: Row(
                        children: [
                          const Icon(Icons.delete_sweep_outlined,
                              color: Colors.red),
                          const SizedBox(width: 8),
                          Text(s.t('clearMonth')),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Row(
                children: [
                  IconButton(
                    onPressed: previousMonth,
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: chooseMonth,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.calendar_month_outlined, size: 20),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                '${monthName(selectedMonth.month)} ${selectedMonth.year}',
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: nextMonth,
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
            ),
          ),
          SizedBox(
            height: 48,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              scrollDirection: Axis.horizontal,
              children: [
                FilterChip(
                  label: Text(s.t('all')),
                  selected: employeeFilter == null,
                  onSelected: (_) => setState(() {
                    employeeFilter = null;
                    _stopSelection();
                  }),
                ),
                const SizedBox(width: 8),
                ...employees.expand(
                  (employee) => [
                    FilterChip(
                      label: Text(employee.name),
                      selected: employeeFilter == employee.id,
                      onSelected: (_) => setState(() {
                        employeeFilter = employee.id;
                        _stopSelection();
                      }),
                    ),
                    const SizedBox(width: 8),
                  ],
                ),
              ],
            ),
          ),
          _selectionBar(),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
            child: Row(
              children: [
                const SizedBox(width: 48),
                ...visible.map(employeeHeader),
              ],
            ),
          ),
          Expanded(
            child: Container(
              margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFE9EDF5)),
              ),
              clipBehavior: Clip.antiAlias,
              child: ListView.builder(
                itemCount: daysInMonth,
                itemBuilder: (context, index) {
                  final date = DateTime(
                    selectedMonth.year,
                    selectedMonth.month,
                    index + 1,
                  );
                  final weekend = date.weekday == DateTime.saturday ||
                      date.weekday == DateTime.sunday;
                  final today = date.year == current.year &&
                      date.month == current.month &&
                      date.day == current.day;
                  final selected = selectionMode && _isSelected(date);

                  return Container(
                    decoration: BoxDecoration(
                      color: selected
                          ? const Color(0xFFEFF6FF)
                          : today
                              ? const Color(0xFFEFF6FF)
                              : weekend
                                  ? const Color(0xFFFAFAFC)
                                  : Colors.white,
                      border: const Border(
                        bottom: BorderSide(color: Color(0xFFF0F2F6)),
                      ),
                    ),
                    child: Row(
                      children: [
                        InkWell(
                          onTap: selectionMode
                              ? () => _toggleSelectedDate(date)
                              : null,
                          child: SizedBox(
                            width: 48,
                            height: 68,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  weekday(date),
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: weekend
                                        ? Colors.redAccent
                                        : const Color(0xFF64748B),
                                  ),
                                ),
                                Text(
                                  '${date.day}',
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w900,
                                    color: selected || today
                                        ? const Color(0xFF2563EB)
                                        : const Color(0xFF111827),
                                  ),
                                ),
                                if (selected)
                                  const Icon(
                                    Icons.check_circle,
                                    size: 13,
                                    color: Color(0xFF2563EB),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        ...visible.map((employee) => shiftCell(employee, date)),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TimeButton extends StatelessWidget {
  final String label;
  final int value;
  final VoidCallback onTap;

  const _TimeButton({
    required this.label,
    required this.value,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 14),
      ),
      child: Column(
        children: [
          Text(label, style: const TextStyle(fontSize: 11)),
          Text(
            formatMinutes(value),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

class _ShiftEditorResult {
  final bool delete;
  final ShiftKind kind;
  final int startMinutes;
  final int endMinutes;
  final int breakMinutes;
  final NotePriority notePriority;
  final String note;
  final bool repeatWeekly;

  const _ShiftEditorResult.delete()
      : delete = true,
        kind = ShiftKind.work,
        startMinutes = 0,
        endMinutes = 0,
        breakMinutes = 0,
        notePriority = NotePriority.none,
        note = '',
        repeatWeekly = false;

  const _ShiftEditorResult.save({
    required this.kind,
    required this.startMinutes,
    required this.endMinutes,
    required this.breakMinutes,
    required this.notePriority,
    required this.note,
    required this.repeatWeekly,
  }) : delete = false;
}
