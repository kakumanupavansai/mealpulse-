import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mealpulse/core/services/impl/menu_table_parser.dart';
import 'package:mealpulse/core/services/impl/ocr_table_builder.dart';
import 'package:mealpulse/core/services/impl/pdf_text_reader.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';

/// A text line [height] 10 tall whose centre is at ([x], [y]).
OcrLine _line(String text, double x, double y, [int page = 0]) => OcrLine(
    text,
    Rect.fromCenter(
        center: Offset(x, y), width: text.length * 5.0, height: 10),
    page);

Map<String, String> _read(List<OcrLine> lines) {
  final menus = MenuTableParser(now: DateTime(2026, 12, 25))
      .parse(OcrTableBuilder().build(lines));
  return {
    for (final menu in menus)
      for (final meal in menu.meals)
        '${menu.date} ${meal.type.name}':
            meal.items.map((i) => i.name).join(', '),
  };
}

void main() {
  test('day labels centred beside their rows own the rows above them', () {
    final result = _read([
      _line('January 2027', 200, 10),
      _line('Day', 30, 30),
      _line('Breakfast', 150, 30),
      _line('Lunch', 300, 30),
      _line('Idli', 150, 50),
      _line('Rice', 300, 50),
      _line('Fri', 30, 58),
      _line('Vada', 150, 65),
      _line('Dal', 300, 65),
      _line('1, 15', 30, 70),
      _line('Rasam', 300, 80),
      _line('Dosa', 150, 95),
      _line('Roti', 300, 95),
      _line('Sat', 30, 103),
      _line('Tea', 150, 110),
      _line('Rajma', 300, 110),
      _line('2, 16', 30, 115),
      _line('Curd', 300, 125),
    ]);
    expect(result['2027-01-01 breakfast'], 'Idli, Vada');
    expect(result['2027-01-15 lunch'], 'Rice, Dal, Rasam');
    expect(result['2027-01-02 breakfast'], 'Dosa, Tea');
    expect(result['2027-01-16 lunch'], 'Roti, Rajma, Curd');
  });

  test('labels beside the first row own the rows below them', () {
    final result = _read([
      _line('Meal', 30, 10),
      _line('1 Jan 2027', 150, 10),
      _line('2 Jan 2027', 300, 10),
      _line('\u2018Breakfast', 30, 30),
      _line('Idli', 150, 30),
      _line('Dosa', 300, 30),
      _line('Sambar', 150, 45),
      _line('Chutney', 300, 45),
      _line('Lunch', 30, 60),
      _line('Rice', 150, 60),
      _line('Roti', 300, 60),
      _line('Dal', 150, 75),
      _line('Rajma', 300, 75),
    ]);
    expect(result, {
      '2027-01-01 breakfast': 'Idli, Sambar',
      '2027-01-01 lunch': 'Rice, Dal',
      '2027-01-02 breakfast': 'Dosa, Chutney',
      '2027-01-02 lunch': 'Roti, Rajma',
    });
  });

  test('a table continues on the next page under a repeated heading', () {
    List<OcrLine> heading(int page) => [
          _line('Date', 30, 10, page),
          _line('Lunch', 150, 10, page),
          _line('Dinner', 300, 10, page),
        ];
    final result = _read([
      ...heading(0),
      _line('1/1/2027', 30, 30),
      _line('Rice', 150, 30),
      _line('Roti', 300, 30),
      ...heading(1),
      _line('2/1/2027', 30, 30, 1),
      _line('Dal', 150, 30, 1),
      _line('Naan', 300, 30, 1),
    ]);
    expect(result, {
      '2027-01-01 lunch': 'Rice',
      '2027-01-01 dinner': 'Roti',
      '2027-01-02 lunch': 'Dal',
      '2027-01-02 dinner': 'Naan',
    });
  });

  test('a PDF with real text is read without OCR', () {
    final document = PdfDocument();
    final graphics = document.pages.add().graphics;
    final font = PdfStandardFont(PdfFontFamily.helvetica, 10);
    const rows = [
      ['Day', 'Breakfast', 'Lunch', 'Dinner'],
      ['Monday', 'Idli, Sambar', 'White Rice', 'Roti'],
      ['Tuesday', 'Masala Dosa', 'Lemon Rice', 'Naan'],
    ];
    graphics.drawString('Menu January 2027', font,
        bounds: const Rect.fromLTWH(150, 0, 200, 20));
    for (var r = 0; r < rows.length; r++) {
      for (var c = 0; c < 4; c++) {
        graphics.drawString(rows[r][c], font,
            bounds: Rect.fromLTWH(c * 120.0, 30 + r * 20.0, 115, 20));
      }
    }
    final bytes = document.saveSync();
    document.dispose();

    final result = _read(PdfTextReader.read(Uint8List.fromList(bytes)));
    expect(result, hasLength(24)); // Four Mondays and four Tuesdays.
    expect(result['2027-01-04 breakfast'], 'Idli, Sambar');
    expect(result['2027-01-05 lunch'], 'Lemon Rice');
  });
}
