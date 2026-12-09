// The one-day report PDF: it renders, keeps only what it is given, and never
// breaks on text the built-in fonts cannot draw.
import 'package:flutter_test/flutter_test.dart';
import 'package:openstrap_edge/integrations/day_report.dart';

void main() {
  test('renders a PDF with metrics and an AI summary', () async {
    final bytes = await renderDayReport(const DayReportData(
      day: '2026-12-09',
      name: 'Alex',
      metrics: [('Recovery', '72%'), ('Sleep', '7h 12m')],
      summary: 'A steady day — recovery is in your usual range.',
      detail: '## Sleep\n- **7h 12m** asleep\n\nKeep the bedtime.',
      generated: '2026-12-09 08:00',
    ));
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
  });

  test('renders with no readings and no summary', () async {
    final bytes = await renderDayReport(const DayReportData(
        day: '2026-12-09', metrics: [], generated: 'now'));
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
  });

  test('text the fonts cannot draw is made safe', () {
    expect(pdfSafe('a — b · c “d” ’e’ …'), "a - b - c \"d\" 'e' ...");
    expect(pdfSafe('ok ഉറക്കം 😀'), 'ok  ');
    expect(pdfSafe('line\nnext'), 'line\nnext');
  });

  test('markdown becomes plain paragraphs', () {
    expect(plainParagraphs('# Title\n\n* **bold** item\nplain `x`'),
        ['Title', '- bold item', 'plain x']);
  });
}
