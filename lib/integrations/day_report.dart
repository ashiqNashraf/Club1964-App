// day_report.dart — one day's health report as a PDF, built on the phone.
//
// The numbers are the ones Today shows (absent ones are left out, never
// filled in); the summary is the AI briefing already written for the day, if
// there is one. Nothing is sent anywhere: the file goes to the share sheet.
import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'report_brand.dart';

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

Future<Uint8List> renderDayReport(DayReportData d,
    {pw.Font? regular, pw.Font? bold}) async {
  final theme = regular == null
      ? null
      : pw.ThemeData.withFont(base: regular, bold: bold ?? regular);
  final doc = pw.Document(title: 'Daily health report ${d.day}', theme: theme);
  String t(String s) => pdfSafe(s);

  // Each reading in its own colour, tinted card, coloured label, big value.
  pw.Widget tile((String, String) m, PdfColor c) => pw.Container(
        width: 164,
        padding: const pw.EdgeInsets.fromLTRB(12, 10, 12, 12),
        decoration: pw.BoxDecoration(
            color: reportTint(c, 0.88),
            border: pw.Border.all(color: reportTint(c, 0.6), width: 0.8),
            borderRadius: const pw.BorderRadius.all(pw.Radius.circular(12))),
        child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Row(children: [
                pw.Container(
                    width: 7,
                    height: 7,
                    decoration:
                        pw.BoxDecoration(color: c, shape: pw.BoxShape.circle)),
                pw.SizedBox(width: 5),
                pw.Expanded(
                    child: pw.Text(t(m.$1),
                        style: pw.TextStyle(
                            fontSize: 9,
                            color: c,
                            fontWeight: pw.FontWeight.bold))),
              ]),
              pw.SizedBox(height: 6),
              pw.Text(t(m.$2),
                  style: pw.TextStyle(
                      fontSize: 19,
                      color: kReportInk,
                      fontWeight: pw.FontWeight.bold)),
            ]),
      );

  final who = [
    if (d.name?.trim().isNotEmpty ?? false) d.name!.trim(),
    d.day,
  ].join(' - ');

  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.fromLTRB(30, 28, 30, 24),
    footer: (ctx) => reportFooter(ctx,
        'Made on the phone from band data. Not medical advice. Generated ${t(d.generated)}.'),
    build: (_) => [
      zoopMasthead(title: 'Daily health report', subtitle: t(who)),
      reportHeading('The day in numbers'),
      if (d.metrics.isEmpty)
        pw.Text('No readings for this day.',
            style: const pw.TextStyle(fontSize: 10, color: kReportGrey))
      else
        pw.Wrap(spacing: 9, runSpacing: 9, children: [
          for (var i = 0; i < d.metrics.length; i++)
            tile(d.metrics[i], kReportPalette[i % kReportPalette.length]),
        ]),
      reportHeading('AI summary'),
      pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.all(14),
        decoration: pw.BoxDecoration(
            color: reportTint(kReportGold, 0.86),
            border: pw.Border.all(color: reportTint(kReportGold, 0.5), width: 0.8),
            borderRadius: const pw.BorderRadius.all(pw.Radius.circular(12))),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            if (d.summary == null && d.detail == null)
              pw.Text(
                  'No AI summary was written for this day. Set up the AI coach and '
                  'open the Daily outlook to write one.',
                  style: const pw.TextStyle(fontSize: 10, color: kReportGrey))
            else ...[
              if (d.summary != null)
                pw.Text(t(d.summary!),
                    style: pw.TextStyle(
                        fontSize: 12.5,
                        color: kReportInk,
                        fontWeight: pw.FontWeight.bold)),
              if (d.detail != null)
                for (final para in plainParagraphs(d.detail!))
                  pw.Padding(
                    padding: const pw.EdgeInsets.only(top: 6),
                    child: pw.Text(t(para),
                        style: const pw.TextStyle(
                            fontSize: 10, color: kReportInk, lineSpacing: 2)),
                  ),
            ],
          ],
        ),
      ),
    ],
  ));
  return doc.save();
}

Future<File> writeDayReport(DayReportData d) async {
  final (regular, bold) = await loadReportFonts();
  final bytes = await renderDayReport(d, regular: regular, bold: bold);
  final file = File(
      '${(await getTemporaryDirectory()).path}/zoop-day-report-${d.day}.pdf');
  await file.writeAsBytes(bytes, flush: true);
  return file;
}
