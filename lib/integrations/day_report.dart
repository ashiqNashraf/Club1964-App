// day_report.dart — one day's health report as a PDF, built on the phone.
//
// The numbers are the ones Today shows (absent ones are left out, never
// filled in); the summary is the AI briefing already written for the day, if
// there is one. Nothing is sent anywhere: the file goes to the share sheet.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

class DayReportData {
  const DayReportData({
    required this.day,
    required this.metrics,
    this.name,
    this.summary,
    this.detail,
    required this.generated,
  });

  /// yyyy-MM-dd.
  final String day;
  final String? name;

  /// (label, value with unit), in display order. Only readings that exist.
  final List<(String, String)> metrics;

  /// The briefing's one-liner, and its longer breakdown (markdown).
  final String? summary;
  final String? detail;
  final String generated;
}

/// The built-in PDF fonts cover Latin-1 only, and a glyph a font lacks breaks
/// the page. Typographic punctuation becomes its ASCII twin; anything else
/// outside Latin-1 is dropped.
String pdfSafe(String s) {
  const map = {
    '‘': "'", '’': "'", '“': '"', '”': '"',
    '–': '-', '—': '-', '•': '-', '·': '-',
    '…': '...', '→': '->', ' ': ' ', ' ': ' ',
    ' ': ' ', '−': '-',
  };
  final b = StringBuffer();
  for (final r in s.runes) {
    final ch = String.fromCharCode(r);
    if (map[ch] case final m?) {
      b.write(m);
    } else if (r == 10 || (r >= 32 && r <= 0xFF)) {
      b.write(ch);
    }
  }
  return b.toString();
}

/// Markdown → plain paragraphs: headings, bullets and emphasis marks removed.
List<String> plainParagraphs(String md) => [
      for (final line in md.split('\n'))
        if (line.trim().isNotEmpty)
          line
              .trim()
              .replaceFirst(RegExp(r'^#+\s*'), '')
              .replaceFirst(RegExp(r'^[-*+]\s+'), '- ')
              .replaceAll(RegExp(r'\*\*|__|`'), ''),
    ];

const _navy = PdfColor.fromInt(0xFF050A33);
const _gold = PdfColor.fromInt(0xFFE8B84B);
const _grey = PdfColor.fromInt(0xFF5B6075);
const _tile = PdfColor.fromInt(0xFFF3F4F8);

Future<Uint8List> renderDayReport(DayReportData d,
    {pw.Font? regular, pw.Font? bold}) async {
  final theme = regular == null
      ? null
      : pw.ThemeData.withFont(base: regular, bold: bold ?? regular);
  final doc = pw.Document(title: 'Daily health report ${d.day}', theme: theme);
  String t(String s) => pdfSafe(s);

  pw.Widget tile((String, String) m) => pw.Container(
        width: 160,
        padding: const pw.EdgeInsets.all(10),
        decoration: const pw.BoxDecoration(
            color: _tile,
            borderRadius: pw.BorderRadius.all(pw.Radius.circular(8))),
        child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(t(m.$1),
                  style: const pw.TextStyle(fontSize: 9, color: _grey)),
              pw.SizedBox(height: 3),
              pw.Text(t(m.$2),
                  style: pw.TextStyle(
                      fontSize: 15, fontWeight: pw.FontWeight.bold)),
            ]),
      );

  pw.Widget heading(String s) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 18, bottom: 6),
        child: pw.Text(s,
            style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
      );

  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.all(32),
    footer: (_) => pw.Text(
        'Zoop by Club 1964 - made on the phone from band data. '
        'Not medical advice. Generated ${d.generated}.',
        style: const pw.TextStyle(fontSize: 8, color: _grey)),
    build: (_) => [
      pw.Container(
        padding: const pw.EdgeInsets.all(16),
        decoration: const pw.BoxDecoration(
            color: _navy,
            borderRadius: pw.BorderRadius.all(pw.Radius.circular(10))),
        child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text('ZOOP BY CLUB 1964',
                  style: pw.TextStyle(
                      fontSize: 9,
                      color: _gold,
                      fontWeight: pw.FontWeight.bold,
                      letterSpacing: 1.2)),
              pw.SizedBox(height: 6),
              pw.Text('Daily health report',
                  style: pw.TextStyle(
                      fontSize: 22,
                      color: PdfColors.white,
                      fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 2),
              pw.Text(
                  t([if (d.name?.trim().isNotEmpty ?? false) d.name!.trim(), d.day]
                      .join(' - ')),
                  style: const pw.TextStyle(
                      fontSize: 11, color: PdfColors.white)),
            ]),
      ),
      heading('The day in numbers'),
      if (d.metrics.isEmpty)
        pw.Text('No readings for this day.',
            style: const pw.TextStyle(fontSize: 10, color: _grey))
      else
        pw.Wrap(spacing: 10, runSpacing: 10, children: [
          for (final m in d.metrics) tile(m),
        ]),
      heading('AI summary'),
      if (d.summary == null && d.detail == null)
        pw.Text(
            'No AI summary was written for this day. Set up the AI coach and '
            'open the Daily outlook to write one.',
            style: const pw.TextStyle(fontSize: 10, color: _grey))
      else ...[
        if (d.summary != null)
          pw.Text(t(d.summary!),
              style: pw.TextStyle(
                  fontSize: 12, fontWeight: pw.FontWeight.bold)),
        if (d.detail != null)
          for (final para in plainParagraphs(d.detail!))
            pw.Padding(
              padding: const pw.EdgeInsets.only(top: 6),
              child: pw.Text(t(para),
                  style: const pw.TextStyle(fontSize: 10, lineSpacing: 2)),
            ),
      ],
    ],
  ));
  return doc.save();
}

/// Lexend when the app bundle has it; the PDF's built-in font otherwise.
Future<(pw.Font?, pw.Font?)> _fonts() async {
  try {
    final r = await rootBundle.load('assets/fonts/Lexend/Lexend-Regular.ttf');
    final b = await rootBundle.load('assets/fonts/Lexend/Lexend-SemiBold.ttf');
    return (pw.Font.ttf(r), pw.Font.ttf(b));
  } catch (_) {
    return (null, null);
  }
}

Future<File> writeDayReport(DayReportData d) async {
  final (regular, bold) = await _fonts();
  final bytes = await renderDayReport(d, regular: regular, bold: bold);
  final file = File(
      '${(await getTemporaryDirectory()).path}/zoop-day-report-${d.day}.pdf');
  await file.writeAsBytes(bytes, flush: true);
  return file;
}
