import 'dart:io';
import 'package:csv/csv.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import '../models/task.dart';
import '../models/focus_session.dart';

class ExportService {
  /// Formats a [DateTime] as `YYYY-MM-DD` or `YYYY-MM-DD HH:mm`.
  String _formatDate(DateTime dt, {bool includeTime = false}) {
    final local = dt.toLocal();
    final y = local.year.toString().padLeft(4, '0');
    final m = local.month.toString().padLeft(2, '0');
    final d = local.day.toString().padLeft(2, '0');
    if (!includeTime) return '$y-$m-$d';
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '$y-$m-$d $hh:$mm';
  }

  /// Replaces/strips characters unsupported by standard PDF Type1 fonts
  /// so they never render as a missing-glyph box (☒).
  String _sanitizePdfText(String input) {
    final normalized = input
        .replaceAll('\u2014', '-') // em dash
        .replaceAll('\u2013', '-') // en dash
        .replaceAll('\u2018', "'")
        .replaceAll('\u2019', "'")
        .replaceAll('\u201C', '"')
        .replaceAll('\u201D', '"')
        .replaceAll('\u2022', '*') // bullet
        .replaceAll('\u2026', '...'); // ellipsis
    return normalized.replaceAll(RegExp(r'[^\x20-\x7E\xA0-\xFF]'), '').trim();
  }

  String _formatStatus(TaskStatus status) {
    switch (status) {
      case TaskStatus.pending:
        return 'Pending';
      case TaskStatus.completed:
        return 'Completed';
      case TaskStatus.archived:
        return 'Archived';
    }
  }

  // ─── CSV ─────────────────────────────────────────────────────────────────────

  Future<void> exportTasksToCSV(List<Task> tasks) async {
    final rows = [
      ['ID', 'Title', 'Description', 'Due Date', 'Priority', 'Status', 'Tags'],
      ...tasks.map((t) => [
            t.id,
            t.title,
            t.description ?? '',
            t.dueDate != null ? _formatDate(t.dueDate!) : '',
            t.priority.name.toUpperCase(),
            _formatStatus(t.status),
            t.tags.join('; '),
          ]),
    ];

    final csv = '\uFEFF${const ListToCsvConverter().convert(rows)}';
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/rise_tomorrow_tasks.csv');
    await file.writeAsString(csv);

    await Share.shareXFiles(
      [XFile(file.path)],
      subject: 'Rise Tomorrow - Tasks Export',
    );
  }

  Future<void> exportSessionsToCSV(List<FocusSession> sessions) async {
    final rows = [
      ['ID', 'Name', 'Type', 'Start', 'End', 'Duration (min)', 'Completed'],
      ...sessions.map((s) => [
            s.id,
            s.sessionName,
            s.type.label,
            _formatDate(s.startTime, includeTime: true),
            _formatDate(s.endTime, includeTime: true),
            s.actualDuration.toString(),
            s.completed ? 'Yes' : 'No',
          ]),
    ];

    final csv = '\uFEFF${const ListToCsvConverter().convert(rows)}';
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/rise_tomorrow_sessions.csv');
    await file.writeAsString(csv);

    await Share.shareXFiles(
      [XFile(file.path)],
      subject: 'Rise Tomorrow - Focus Sessions Export',
    );
  }

  // ─── PDF ─────────────────────────────────────────────────────────────────────

  Future<void> exportTasksToPDF(List<Task> tasks) async {
    final pdf = pw.Document();
    final total = tasks.length;
    final completed = tasks.where((t) => t.status == TaskStatus.completed).length;
    final pending = total - completed;
    final highPriority =
        tasks.where((t) => t.priority == Priority.high).length;

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        footer: (ctx) => pw.Container(
          alignment: pw.Alignment.centerRight,
          margin: const pw.EdgeInsets.only(top: 12),
          child: pw.Text(
            'Rise Tomorrow  |  Page ${ctx.pageNumber} of ${ctx.pagesCount}',
            style: const pw.TextStyle(
              fontSize: 9,
              color: PdfColor.fromInt(0xFF6B7280),
            ),
          ),
        ),
        build: (ctx) => [
          pw.Container(
            padding: const pw.EdgeInsets.only(bottom: 12),
            decoration: const pw.BoxDecoration(
              border: pw.Border(
                bottom: pw.BorderSide(
                  color: PdfColor.fromInt(0xFF6366F1),
                  width: 2,
                ),
              ),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'Rise Tomorrow - Task Report',
                      style: pw.TextStyle(
                        fontSize: 20,
                        fontWeight: pw.FontWeight.bold,
                        color: const PdfColor.fromInt(0xFF111827),
                      ),
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      'Generated: ${_formatDate(DateTime.now(), includeTime: true)}',
                      style: const pw.TextStyle(
                        fontSize: 10,
                        color: PdfColor.fromInt(0xFF6B7280),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 16),
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: pw.BoxDecoration(
              color: const PdfColor.fromInt(0xFFF3F4F6),
              borderRadius: pw.BorderRadius.circular(6),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                _summaryStat('Total Tasks', '$total'),
                _summaryStat('Completed', '$completed'),
                _summaryStat('Remaining', '$pending'),
                _summaryStat('High Priority', '$highPriority'),
              ],
            ),
          ),
          pw.SizedBox(height: 18),
          if (tasks.isEmpty)
            pw.Center(
              child: pw.Padding(
                padding: const pw.EdgeInsets.symmetric(vertical: 32),
                child: pw.Text(
                  'No tasks available to export.',
                  style: const pw.TextStyle(
                    fontSize: 12,
                    color: PdfColor.fromInt(0xFF6B7280),
                  ),
                ),
              ),
            )
          else
            pw.TableHelper.fromTextArray(
              headers: ['Task', 'Priority', 'Due Date', 'Status'],
              data: tasks
                  .map((t) => [
                        _sanitizePdfText(t.title).isEmpty
                            ? '(Untitled Task)'
                            : _sanitizePdfText(t.title),
                        t.priority.name.toUpperCase(),
                        t.dueDate != null ? _formatDate(t.dueDate!) : '-',
                        _formatStatus(t.status),
                      ])
                  .toList(),
              headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
                fontSize: 10,
              ),
              headerDecoration: const pw.BoxDecoration(
                color: PdfColor.fromInt(0xFF6366F1),
              ),
              cellStyle: const pw.TextStyle(
                fontSize: 10,
                color: PdfColor.fromInt(0xFF1F2937),
              ),
              cellPadding:
                  const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              oddRowDecoration: const pw.BoxDecoration(
                color: PdfColor.fromInt(0xFFF9FAFB),
              ),
              rowDecoration: const pw.BoxDecoration(
                border: pw.Border(
                  bottom: pw.BorderSide(color: PdfColor.fromInt(0xFFE5E7EB)),
                ),
              ),
              columnWidths: {
                0: const pw.FlexColumnWidth(3),
                1: const pw.FlexColumnWidth(1.1),
                2: const pw.FlexColumnWidth(1.3),
                3: const pw.FlexColumnWidth(1.3),
              },
              cellAlignments: {
                0: pw.Alignment.centerLeft,
                1: pw.Alignment.center,
                2: pw.Alignment.center,
                3: pw.Alignment.center,
              },
            ),
        ],
      ),
    );

    await Printing.sharePdf(
      bytes: await pdf.save(),
      filename: 'rise_tomorrow_tasks.pdf',
    );
  }

  pw.Widget _summaryStat(String label, String value) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          label,
          style: const pw.TextStyle(
            fontSize: 9,
            color: PdfColor.fromInt(0xFF6B7280),
          ),
        ),
        pw.SizedBox(height: 2),
        pw.Text(
          value,
          style: pw.TextStyle(
            fontSize: 13,
            fontWeight: pw.FontWeight.bold,
            color: const PdfColor.fromInt(0xFF111827),
          ),
        ),
      ],
    );
  }
}
