import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../data/database_service.dart';
import '../l10n/app_strings.dart';
import '../services/excel_service.dart';

class ExcelScreen extends StatefulWidget {
  final AppLanguage language;
  final VoidCallback onDataChanged;

  const ExcelScreen({
    super.key,
    required this.language,
    required this.onDataChanged,
  });

  @override
  State<ExcelScreen> createState() => _ExcelScreenState();
}

class _ExcelScreenState extends State<ExcelScreen> {
  late final ExcelService excel = ExcelService(DatabaseService.instance);
  bool busy = false;

  AppStrings get s => AppStrings(widget.language);

  void message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> exportFile() async {
    setState(() => busy = true);
    try {
      final bytes = await excel.exportWorkbook();
      final now = DateTime.now();
      final name = 'grafik_${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}.xlsx';
      final result = await FilePicker.saveFile(
        fileName: name,
        bytes: bytes,
        mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      );
      if (!kIsWeb && result == null) {
        message(s.t('operationCancelled'));
      } else {
        message(s.t('exportSuccess'));
      }
    } catch (e) {
      message('${s.t('exportError')} $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> importFile() async {
    setState(() => busy = true);
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['xlsx'],
      );
      if (file == null) {
        message(s.t('operationCancelled'));
        return;
      }
      final Uint8List bytes = await file.readAsBytes();
      await excel.importWorkbook(bytes);
      widget.onDataChanged();
      message(s.t('importSuccess'));
    } catch (e) {
      message('${s.t('importError')} $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 18, 14, 24),
        children: [
          Text(s.t('excel'), style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900)),
          const SizedBox(height: 14),
          _ActionCard(
            icon: Icons.file_upload_outlined,
            title: s.t('exportExcel'),
            description: s.t('exportDesc'),
            buttonText: s.t('exportExcel'),
            onPressed: busy ? null : exportFile,
          ),
          const SizedBox(height: 12),
          _ActionCard(
            icon: Icons.file_download_outlined,
            title: s.t('importExcel'),
            description: s.t('importDesc'),
            buttonText: s.t('importExcel'),
            onPressed: busy ? null : importFile,
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.info_outline, color: Color(0xFF2563EB)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.t('excelFormat'), style: const TextStyle(fontWeight: FontWeight.w900)),
                        const SizedBox(height: 6),
                        Text(s.t('excelFormatDesc'), style: const TextStyle(color: Color(0xFF64748B), height: 1.4)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (busy) ...[
            const SizedBox(height: 18),
            const Center(child: CircularProgressIndicator()),
          ],
        ],
      ),
    );
  }
}

class _ActionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  final String buttonText;
  final VoidCallback? onPressed;

  const _ActionCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.buttonText,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(color: const Color(0xFFDCFCE7), borderRadius: BorderRadius.circular(16)),
              child: Icon(icon, color: const Color(0xFF15803D)),
            ),
            const SizedBox(height: 14),
            Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
            const SizedBox(height: 6),
            Text(description, style: const TextStyle(color: Color(0xFF64748B), height: 1.4)),
            const SizedBox(height: 16),
            SizedBox(width: double.infinity, child: FilledButton.icon(onPressed: onPressed, icon: Icon(icon), label: Text(buttonText))),
          ],
        ),
      ),
    );
  }
}
