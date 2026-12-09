// report_brand.dart — the Zoop by Club 1964 look shared by every PDF the app
// writes: the navy masthead with the gold mark, the metric palette, the
// footer with page numbers. One place, so the day report and the doctor
// report read as the same product.
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

const kReportNavy = PdfColor.fromInt(0xFF050A33);
const kReportNavy2 = PdfColor.fromInt(0xFF151A40);
const kReportGold = PdfColor.fromInt(0xFFE8B84B);
const kReportInk = PdfColor.fromInt(0xFF151A40);
const kReportGrey = PdfColor.fromInt(0xFF5B6075);

/// The metric colours, in the order tiles take them: the same hues the app
/// draws recovery, sleep, heart, breathing, strain and energy in.
const kReportPalette = <PdfColor>[
  PdfColor.fromInt(0xFF22A06B), // green
  PdfColor.fromInt(0xFF3B82F6), // blue
  PdfColor.fromInt(0xFFE5484D), // red
  PdfColor.fromInt(0xFF8B5CF6), // purple
  PdfColor.fromInt(0xFF14B8A6), // teal
  PdfColor.fromInt(0xFFF59E0B), // orange
  PdfColor.fromInt(0xFFD4A017), // gold
  PdfColor.fromInt(0xFF6366F1), // indigo
];

/// [c] mixed towards white: 0 is [c], 1 is white.
PdfColor reportTint(PdfColor c, double towardsWhite) => PdfColor(
      c.red + (1 - c.red) * towardsWhite,
      c.green + (1 - c.green) * towardsWhite,
      c.blue + (1 - c.blue) * towardsWhite,
    );

/// The mark: a gold rounded square with a navy Z.
pw.Widget zoopMark({double size = 34}) => pw.Container(
      width: size,
      height: size,
      alignment: pw.Alignment.center,
      decoration: pw.BoxDecoration(
          color: kReportGold,
          borderRadius: pw.BorderRadius.all(pw.Radius.circular(size * 0.28))),
      child: pw.Text('Z',
          style: pw.TextStyle(
              fontSize: size * 0.62,
              color: kReportNavy,
              fontWeight: pw.FontWeight.bold)),
    );

/// The masthead: mark and wordmark on the left, the report's title and its
/// subject on the right, on navy with a gold rule underneath.
pw.Widget zoopMasthead({required String title, required String subtitle}) =>
    pw.Column(children: [
      pw.Container(
        padding: const pw.EdgeInsets.fromLTRB(18, 16, 18, 16),
        decoration: const pw.BoxDecoration(
            color: kReportNavy,
            borderRadius: pw.BorderRadius.only(
                topLeft: pw.Radius.circular(14),
                topRight: pw.Radius.circular(14))),
        child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              zoopMark(),
              pw.SizedBox(width: 10),
              pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('Zoop',
                        style: pw.TextStyle(
                            fontSize: 24,
                            color: kReportGold,
                            fontWeight: pw.FontWeight.bold)),
                    pw.Text('by Club 1964',
                        style: const pw.TextStyle(
                            fontSize: 9, color: PdfColors.white)),
                  ]),
              pw.Spacer(),
              pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(title,
                        style: pw.TextStyle(
                            fontSize: 16,
                            color: PdfColors.white,
                            fontWeight: pw.FontWeight.bold)),
                    pw.SizedBox(height: 3),
                    pw.Text(subtitle,
                        style: pw.TextStyle(
                            fontSize: 10,
                            color: reportTint(kReportGold, 0.35))),
                  ]),
            ]),
      ),
      pw.Container(
        height: 5,
        decoration: const pw.BoxDecoration(
            color: kReportGold,
            borderRadius: pw.BorderRadius.only(
                bottomLeft: pw.Radius.circular(14),
                bottomRight: pw.Radius.circular(14))),
      ),
    ]);

/// A section heading: a short gold bar, then the title in ink.
pw.Widget reportHeading(String s) => pw.Padding(
      padding: const pw.EdgeInsets.only(top: 20, bottom: 8),
      child: pw.Row(children: [
        pw.Container(
            width: 4,
            height: 14,
            decoration: const pw.BoxDecoration(
                color: kReportGold,
                borderRadius: pw.BorderRadius.all(pw.Radius.circular(2)))),
        pw.SizedBox(width: 7),
        pw.Text(s,
            style: pw.TextStyle(
                fontSize: 13,
                color: kReportInk,
                fontWeight: pw.FontWeight.bold)),
      ]),
    );

/// The footer on every page: brand, the note, and page x of y.
pw.Widget reportFooter(pw.Context ctx, String note) => pw.Container(
      padding: const pw.EdgeInsets.only(top: 8),
      decoration: const pw.BoxDecoration(
          border: pw.Border(
              top: pw.BorderSide(color: kReportGold, width: 0.8))),
      child: pw.Row(children: [
        pw.Text('Zoop by Club 1964',
            style: pw.TextStyle(
                fontSize: 8,
                color: kReportInk,
                fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(width: 8),
        pw.Expanded(
            child: pw.Text(note,
                style: const pw.TextStyle(fontSize: 7, color: kReportGrey))),
        pw.Text('${ctx.pageNumber} / ${ctx.pagesCount}',
            style: const pw.TextStyle(fontSize: 8, color: kReportGrey)),
      ]),
    );

/// Lexend when the app bundle has it; the PDF's built-in font otherwise
/// (tests, and any build that drops the asset).
Future<(pw.Font?, pw.Font?)> loadReportFonts() async {
  try {
    final r = await rootBundle.load('assets/fonts/Lexend/Lexend-Regular.ttf');
    final b = await rootBundle.load('assets/fonts/Lexend/Lexend-SemiBold.ttf');
    return (pw.Font.ttf(r), pw.Font.ttf(b));
  } catch (_) {
    return (null, null);
  }
}
