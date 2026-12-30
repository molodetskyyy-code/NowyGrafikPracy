import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:excel/excel.dart';
import 'package:xml/xml.dart';

import '../data/database_service.dart';
import '../models/app_models.dart';

class ExcelService {
  final DatabaseService db;
  ExcelService(this.db);

  /// Simple schedule export only.
  ///
  /// The workbook contains exactly one sheet: "Grafik".
  /// Columns are:
  /// Data | Od | Do | <employee 1> | <employee 2> | <employee 3>
  ///
  /// An "X" means that employee works in that time range.
  Future<Uint8List> exportWorkbook() async {
    final employees = await db.getEmployees();
    final shifts = await db.getAllShifts();

    final excel = Excel.createExcel();
    excel.rename('Sheet1', 'Grafik');
    final sheet = excel['Grafik'];

    sheet.appendRow([
      TextCellValue('Data'),
      TextCellValue('Od'),
      TextCellValue('Do'),
      ...employees.map((e) => TextCellValue(e.name)),
    ]);

    final workShifts = shifts
        .where((s) => s.kind == ShiftKind.work || s.kind == ShiftKind.other)
        .toList()
      ..sort((a, b) {
        final dateCompare = a.date.compareTo(b.date);
        if (dateCompare != 0) return dateCompare;
        final startCompare = a.startMinutes.compareTo(b.startMinutes);
        if (startCompare != 0) return startCompare;
        return a.endMinutes.compareTo(b.endMinutes);
      });

    final grouped = <String, _ExportRow>{};
    for (final shift in workShifts) {
      final key = '${formatIsoDate(shift.date)}|${shift.startMinutes}|${shift.endMinutes}';
      final row = grouped.putIfAbsent(
        key,
        () => _ExportRow(
          date: shift.date,
          startMinutes: shift.startMinutes,
          endMinutes: shift.endMinutes,
        ),
      );
      row.employeeIds.add(shift.employeeId);
    }

    for (final row in grouped.values) {
      sheet.appendRow([
        TextCellValue(formatIsoDate(row.date)),
        TextCellValue(formatMinutes(row.startMinutes)),
        TextCellValue(formatMinutes(row.endMinutes)),
        ...employees.map(
          (employee) => TextCellValue(
            row.employeeIds.contains(employee.id) ? 'X' : '',
          ),
        ),
      ]);
    }

    final bytes = excel.save();
    if (bytes == null) throw StateError('Excel encoder returned no data');
    return Uint8List.fromList(bytes);
  }

  /// Imports a simple one-sheet workbook and deliberately ignores styles.xml.
  ///
  /// Required sheet: "Grafik"
  /// Required columns: Data | Od | Do | <employee 1> | <employee 2> | <employee 3>
  ///
  /// In employee columns any positive marker means "works":
  /// X, 1, +, tak, yes, true, the employee name, etc.
  /// Empty cell / 0 / nie / no / false means no shift for that person.
  Future<void> importWorkbook(Uint8List bytes) async {
    final workbook = _readXlsxWithoutStyles(bytes);
    final sheet = workbook['Grafik'];
    if (sheet == null || sheet.isEmpty) {
      throw const FormatException('Brak arkusza Grafik');
    }

    final header = sheet.first;
    final employees = await db.getEmployees();

    final dataColumn = _findHeaderColumn(header, ['data', 'date', 'дата']);
    final fromColumn = _findHeaderColumn(header, ['od', 'from', 'від', 'с']);
    final toColumn = _findHeaderColumn(header, ['do', 'to', 'до', 'по']);

    if (dataColumn == null || fromColumn == null || toColumn == null) {
      throw const FormatException('Excel musi mieć kolumny: Data, Od, Do');
    }

    final employeeColumns = <int, int>{};

    for (var index = 0; index < employees.length; index++) {
      final employee = employees[index];
      final exact = _findHeaderColumn(header, [employee.name.toLowerCase()]);
      if (exact != null) {
        employeeColumns[exact] = employee.id;
        continue;
      }

      // Fallback: the first three columns after Data/Od/Do map to employees 1-3.
      final fallbackColumn = 3 + index;
      if (header.containsKey(fallbackColumn)) {
        employeeColumns[fallbackColumn] = employee.id;
      }
    }

    if (employeeColumns.isEmpty) {
      throw const FormatException('Nie znaleziono kolumn z imionami pracowników');
    }

    for (var rowIndex = 1; rowIndex < sheet.length; rowIndex++) {
      final row = sheet[rowIndex];
      final date = _parseDate(_value(row, dataColumn));
      if (date == null) continue;

      final start = _parseTime(_value(row, fromColumn));
      final end = _parseTime(_value(row, toColumn));
      if (start == null || end == null) continue;

      for (final entry in employeeColumns.entries) {
        final marker = _value(row, entry.key);
        if (!_isPositiveMarker(marker)) continue;

        await db.upsertShift(
          WorkShift(
            employeeId: entry.value,
            date: date,
            startMinutes: start,
            endMinutes: end,
            breakMinutes: 0,
            kind: ShiftKind.work,
          ),
        );
      }
    }
  }

  int? _findHeaderColumn(Map<int, String> header, List<String> candidates) {
    final normalizedCandidates = candidates.map(_normalizeHeader).toSet();
    for (final entry in header.entries) {
      if (normalizedCandidates.contains(_normalizeHeader(entry.value))) {
        return entry.key;
      }
    }
    return null;
  }

  String _normalizeHeader(String value) =>
      value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  bool _isPositiveMarker(String value) {
    final text = value.trim().toLowerCase();
    if (text.isEmpty) return false;
    if (const {'0', 'nie', 'no', 'false', '-', 'n'}.contains(text)) return false;
    return true;
  }

  DateTime? _parseDate(String value) {
    final text = value.trim();
    if (text.isEmpty) return null;

    final iso = DateTime.tryParse(text);
    if (iso != null) return DateTime(iso.year, iso.month, iso.day);

    final local = RegExp(r'^(\d{1,2})[./-](\d{1,2})[./-](\d{4})$')
        .firstMatch(text);
    if (local != null) {
      final day = int.parse(local.group(1)!);
      final month = int.parse(local.group(2)!);
      final year = int.parse(local.group(3)!);
      return DateTime(year, month, day);
    }

    final serial = double.tryParse(text.replaceAll(',', '.'));
    if (serial != null && serial > 20000 && serial < 100000) {
      final base = DateTime(1899, 12, 30);
      return base.add(Duration(days: serial.floor()));
    }

    return null;
  }

  int? _parseTime(String value) {
    final text = value.trim();
    if (text.isEmpty) return null;

    final normalized = text.replaceAll('.', ':');
    final match = RegExp(r'^(\d{1,2})(?::(\d{1,2}))?$').firstMatch(normalized);
    if (match != null) {
      final hour = int.tryParse(match.group(1) ?? '');
      final minute = int.tryParse(match.group(2) ?? '0') ?? 0;
      if (hour != null && hour <= 23 && minute <= 59) {
        return hour * 60 + minute;
      }
    }

    // Excel stores time-only cells as a fraction of a day.
    final fraction = double.tryParse(text.replaceAll(',', '.'));
    if (fraction != null && fraction >= 0 && fraction < 1) {
      return (fraction * 24 * 60).round() % (24 * 60);
    }

    return null;
  }

  String _value(Map<int, String> row, int column) => row[column] ?? '';

  /// Minimal XLSX reader that never opens xl/styles.xml.
  Map<String, List<Map<int, String>>> _readXlsxWithoutStyles(Uint8List bytes) {
    final archive = ZipDecoder().decodeBytes(bytes);
    final sharedStrings = _readSharedStrings(archive);

    final workbookXml = _xmlFile(archive, 'xl/workbook.xml');
    final relsXml = _xmlFile(archive, 'xl/_rels/workbook.xml.rels');
    if (workbookXml == null || relsXml == null) {
      throw const FormatException('Nieprawidłowy plik XLSX');
    }

    final relationships = <String, String>{};
    for (final element in relsXml.descendants.whereType<XmlElement>()) {
      if (element.name.local != 'Relationship') continue;
      final id = element.getAttribute('Id');
      final target = element.getAttribute('Target');
      if (id != null && target != null) {
        relationships[id] = _normalizeXlsxTarget(target);
      }
    }

    final result = <String, List<Map<int, String>>>{};

    for (final sheet in workbookXml.descendants.whereType<XmlElement>()) {
      if (sheet.name.local != 'sheet') continue;
      final name = sheet.getAttribute('name');
      final relationshipId = sheet.attributes
          .where((attribute) => attribute.name.local == 'id')
          .map((attribute) => attribute.value)
          .firstOrNull;
      if (name == null || relationshipId == null) continue;

      final path = relationships[relationshipId];
      if (path == null) continue;

      final sheetXml = _xmlFile(archive, path);
      if (sheetXml == null) continue;
      result[name] = _readWorksheet(sheetXml, sharedStrings);
    }

    return result;
  }

  List<String> _readSharedStrings(Archive archive) {
    final xml = _xmlFile(archive, 'xl/sharedStrings.xml');
    if (xml == null) return const [];

    final values = <String>[];
    for (final si in xml.descendants.whereType<XmlElement>()) {
      if (si.name.local != 'si') continue;
      final text = si.descendants
          .whereType<XmlElement>()
          .where((element) => element.name.local == 't')
          .map((element) => element.innerText)
          .join();
      values.add(text);
    }
    return values;
  }

  List<Map<int, String>> _readWorksheet(
    XmlDocument xml,
    List<String> sharedStrings,
  ) {
    final rows = <Map<int, String>>[];

    for (final rowElement in xml.descendants.whereType<XmlElement>()) {
      if (rowElement.name.local != 'row') continue;
      final row = <int, String>{};

      for (final cell in rowElement.children.whereType<XmlElement>()) {
        if (cell.name.local != 'c') continue;
        final reference = cell.getAttribute('r') ?? '';
        final column = _columnIndexFromReference(reference);
        final type = cell.getAttribute('t') ?? '';

        String value = '';
        if (type == 'inlineStr') {
          value = cell.descendants
              .whereType<XmlElement>()
              .where((element) => element.name.local == 't')
              .map((element) => element.innerText)
              .join();
        } else {
          final valueElement = cell.descendants
              .whereType<XmlElement>()
              .where((element) => element.name.local == 'v')
              .firstOrNull;
          final raw = valueElement?.innerText ?? '';

          if (type == 's') {
            final index = int.tryParse(raw);
            value = index != null && index >= 0 && index < sharedStrings.length
                ? sharedStrings[index]
                : raw;
          } else if (type == 'b') {
            value = raw == '1' ? 'true' : 'false';
          } else {
            value = raw;
          }
        }

        row[column] = value;
      }

      rows.add(row);
    }

    return rows;
  }

  int _columnIndexFromReference(String reference) {
    final letters = RegExp(r'^[A-Za-z]+').firstMatch(reference)?.group(0);
    if (letters == null || letters.isEmpty) return 0;

    var value = 0;
    for (final code in letters.toUpperCase().codeUnits) {
      value = value * 26 + (code - 64);
    }
    return value - 1;
  }

  XmlDocument? _xmlFile(Archive archive, String path) {
    for (final file in archive.files) {
      if (!file.isFile) continue;
      if (file.name.replaceAll('\\', '/') != path) continue;

      final content = file.content;
      final data = content is Uint8List
          ? content
          : Uint8List.fromList((content as List).cast<int>());
      return XmlDocument.parse(utf8.decode(data, allowMalformed: true));
    }
    return null;
  }

  String _normalizeXlsxTarget(String target) {
    var value = target.replaceAll('\\', '/');
    while (value.startsWith('../')) {
      value = value.substring(3);
    }
    if (value.startsWith('/')) value = value.substring(1);
    if (!value.startsWith('xl/')) value = 'xl/$value';
    return value;
  }
}

class _ExportRow {
  final DateTime date;
  final int startMinutes;
  final int endMinutes;
  final Set<int> employeeIds = {};

  _ExportRow({
    required this.date,
    required this.startMinutes,
    required this.endMinutes,
  });
}

extension _FirstOrNull<E> on Iterable<E> {
  E? get firstOrNull => isEmpty ? null : first;
}
