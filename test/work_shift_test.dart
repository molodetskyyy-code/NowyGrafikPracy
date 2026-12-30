import 'package:flutter_test/flutter_test.dart';
import 'package:grafik_pracy/models/app_models.dart';

void main() {
  const hourlyRate = 30.25;
  final date = DateTime(2026, 12, 30);

  test('Existing vacation and sick leave count eight paid hours each', () {
    final oldEntry = WorkShift(
      employeeId: 1,
      date: date,
      startMinutes: 0,
      endMinutes: 0,
      breakMinutes: 15,
      kind: ShiftKind.vacation,
    );
    final vacation = WorkShift.fromMap(oldEntry.toMap());
    final sick = WorkShift.fromMap({...oldEntry.toMap(), 'kind': 'sick'});

    expect(vacation.paidHours, 8);
    expect(vacation.payAtRate(hourlyRate), 242);
    expect(sick.paidHours, 8);
    expect(sick.payAtRate(hourlyRate), closeTo(193.60, 0.000001));
    expect(vacation.paidHours + sick.paidHours, 16);
  });

  test('Overnight work deducts breaks and ordinary days off remain unpaid', () {
    final nightShift = WorkShift(
      employeeId: 1,
      date: date,
      startMinutes: 22 * 60,
      endMinutes: 6 * 60,
      breakMinutes: 30,
    );
    final dayOff = nightShift.copyWith(kind: ShiftKind.dayOff);

    expect(nightShift.paidHours, 7.5);
    expect(nightShift.payAtRate(hourlyRate), 226.875);
    expect(nightShift.copyWith(kind: ShiftKind.other).paidHours, 7.5);
    expect(dayOff.paidHours, 0);
    expect(dayOff.payAtRate(hourlyRate), 0);
  });
}
