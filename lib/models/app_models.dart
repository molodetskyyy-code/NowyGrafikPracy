import 'package:flutter/material.dart';

enum ShiftKind { work, dayOff, vacation, sick, other }
enum NotePriority { none, low, normal, high, urgent }

typedef ShiftSlot = ({int employeeId, DateTime date});

class Employee {
  final int id;
  String name;
  double hourlyRate;
  int colorValue;

  Employee({
    required this.id,
    required this.name,
    required this.hourlyRate,
    required this.colorValue,
  });

  factory Employee.fromMap(Map<String, Object?> map) => Employee(
        id: map['id'] as int,
        name: map['name'] as String,
        hourlyRate: (map['hourly_rate'] as num).toDouble(),
        colorValue: map['color_value'] as int,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'hourly_rate': hourlyRate,
        'color_value': colorValue,
      };

  Color get color => Color(colorValue);
}

class WorkShift {
  final int employeeId;
  final DateTime date;
  final int startMinutes;
  final int endMinutes;
  final int breakMinutes;
  final ShiftKind kind;
  final String note;
  final NotePriority notePriority;

  const WorkShift({
    required this.employeeId,
    required this.date,
    this.startMinutes = 9 * 60,
    this.endMinutes = 17 * 60,
    this.breakMinutes = 0,
    this.kind = ShiftKind.work,
    this.note = '',
    this.notePriority = NotePriority.none,
  });

  WorkShift copyWith({
    int? employeeId,
    DateTime? date,
    int? startMinutes,
    int? endMinutes,
    int? breakMinutes,
    ShiftKind? kind,
    String? note,
    NotePriority? notePriority,
  }) {
    return WorkShift(
      employeeId: employeeId ?? this.employeeId,
      date: date ?? this.date,
      startMinutes: startMinutes ?? this.startMinutes,
      endMinutes: endMinutes ?? this.endMinutes,
      breakMinutes: breakMinutes ?? this.breakMinutes,
      kind: kind ?? this.kind,
      note: note ?? this.note,
      notePriority: notePriority ?? this.notePriority,
    );
  }

  double get hours {
    if (kind != ShiftKind.work && kind != ShiftKind.other) return 0;
    var minutes = endMinutes - startMinutes;
    if (minutes < 0) minutes += 24 * 60;
    minutes = (minutes - breakMinutes).clamp(0, 24 * 60).toInt();
    return minutes / 60.0;
  }

  double get paidHours => switch (kind) {
        ShiftKind.vacation || ShiftKind.sick => 8.0,
        _ => hours,
      };

  double payAtRate(double hourlyRate) =>
      paidHours * hourlyRate * (kind == ShiftKind.sick ? 0.8 : 1.0);

  factory WorkShift.fromMap(Map<String, Object?> map) => WorkShift(
        employeeId: map['employee_id'] as int,
        date: DateTime.parse(map['date'] as String),
        startMinutes: map['start_minutes'] as int,
        endMinutes: map['end_minutes'] as int,
        breakMinutes: map['break_minutes'] as int,
        kind: ShiftKind.values.byName(map['kind'] as String),
        note: (map['note'] as String?) ?? '',
        notePriority: _priorityFromDb(map['note_priority'] as String?),
      );

  Map<String, Object?> toMap() => {
        'employee_id': employeeId,
        'date': formatIsoDate(date),
        'start_minutes': startMinutes,
        'end_minutes': endMinutes,
        'break_minutes': breakMinutes,
        'kind': kind.name,
        'note': note,
        'note_priority': notePriority.name,
      };
}

NotePriority _priorityFromDb(String? value) {
  if (value == null || value.isEmpty) return NotePriority.none;
  for (final priority in NotePriority.values) {
    if (priority.name == value) return priority;
  }
  return NotePriority.none;
}

String formatIsoDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

String formatMinutes(int total) {
  final hour = (total ~/ 60) % 24;
  final minute = total % 60;
  return '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
}

int timeOfDayToMinutes(TimeOfDay value) => value.hour * 60 + value.minute;
TimeOfDay minutesToTimeOfDay(int value) =>
    TimeOfDay(hour: (value ~/ 60) % 24, minute: value % 60);
