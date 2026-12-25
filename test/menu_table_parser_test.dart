import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mealpulse/core/services/impl/excel_extractor_service.dart';
import 'package:mealpulse/core/services/impl/menu_table_parser.dart';
import 'package:mealpulse/models/models.dart';

final _parser = MenuTableParser(now: DateTime(2026, 12, 25));

const _meals = ['Breakfast', 'Lunch', 'Snacks', 'Dinner'];
const _days = [
  'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday', //
];

/// "2027-01-04 breakfast: Idli, Vada" for each meal, for compact comparisons.
Map<String, String> _flat(List<DailyMenu> menus) => {
      for (final menu in menus)
        for (final meal in menu.meals)
          '${menu.date} ${meal.type.name}':
              meal.items.map((i) => i.name).join(', '),
    };

List<String> _dates(List<DailyMenu> menus) => menus.map((m) => m.date).toList();

String _dish(String day, String meal) =>
    '${day.substring(0, 3)} ${meal.substring(0, 1)} Curry';

void main() {
  group('meals across the top', () {
    test('weekdays without dates cover the four weeks from this Monday', () {
      final menus = _parser.parse([
        ['HOSTEL MENU', '', '', '', ''],
        ['Day', ..._meals],
        for (final d in _days) [d, for (final m in _meals) _dish(d, m)],
      ]);
      expect(menus, hasLength(28));
      expect(menus.first.date, '2026-12-21');
      expect(menus.last.date, '2027-01-17');
      expect(_flat(menus)['2026-12-25 lunch'], 'Fri L Curry');
      expect(_flat(menus)['2027-01-01 lunch'], 'Fri L Curry');
    });

    test('weekdays under a month title cover that month only', () {
      final menus = _parser.parse([
        ['Mess menu January 2027', '', '', '', ''],
        ['', ..._meals],
        for (final d in _days) [d, for (final m in _meals) _dish(d, m)],
      ]);
      expect(menus, hasLength(31));
      expect(_flat(menus)['2027-01-04 dinner'], 'Mon D Curry');
    });

    test('a date range in the title limits a weekly menu', () {
      final menus = _parser.parse([
        ['Menu from 4 Jan 2027 to 10 Jan 2027', '', '', '', ''],
        ['Day', ..._meals],
        for (final d in _days) [d, for (final m in _meals) _dish(d, m)],
      ]);
      expect(menus.first.date, '2027-01-04');
      expect(menus, hasLength(7));
    });

    test('a repeated weekday is a rotating menu', () {
      final menus = _parser.parse([
        ['January 2027', '', ''],
        ['Day', 'Lunch', 'Dinner'],
        ['Monday', 'Week one', 'Rice'],
        ['Tuesday', 'Dal', 'Roti'],
        ['Monday', 'Week two', 'Rice'],
        ['Tuesday', 'Dal', 'Roti'],
      ]);
      final flat = _flat(menus);
      expect(flat['2027-01-04 lunch'], 'Week One');
      expect(flat['2027-01-11 lunch'], 'Week Two');
      expect(flat['2027-01-18 lunch'], 'Week One');
    });

    test('week labels pick the weeks of the month', () {
      final menus = _parser.parse([
        ['January 2027', '', ''],
        ['Day', 'Lunch', 'Dinner'],
        ['Week 1 & 3 Monday', 'Odd weeks', 'Rice'],
        ['Week 2 & 4 Monday', 'Even weeks', 'Rice'],
      ]);
      final flat = _flat(menus);
      expect(flat['2027-01-04 lunch'], 'Odd Weeks');
      expect(flat['2027-01-11 lunch'], 'Even Weeks');
      expect(flat['2027-01-18 lunch'], 'Odd Weeks');
    });

    test('a Date column wins over Day and serial number columns', () {
      final menus = _parser.parse([
        ['S.No', 'Day', 'Date', 'Breakfast', 'Lunch'],
        ['1', 'Friday', '15/01/2027', 'Idli', 'Rice'],
        ['2', 'Saturday', '16/01/2027', 'Dosa', 'Roti'],
      ]);
      expect(_flat(menus), {
        '2027-01-15 breakfast': 'Idli',
        '2027-01-15 lunch': 'Rice',
        '2027-01-16 breakfast': 'Dosa',
        '2027-01-16 lunch': 'Roti',
      });
    });

    test('Veg and Non-Veg columns under one meal are both read', () {
      final menus = _parser.parse([
        ['January 2027', '', '', '', ''],
        ['Date', 'Lunch', 'Lunch', 'Dinner', 'Dinner'],
        ['', 'Veg', 'Non-Veg', 'Veg', 'Non-Veg'],
        ['1', 'Dal', 'Special Gravy', 'Paneer', 'Egg Curry'],
      ]);
      final lunch = menus.single.meals.first.items;
      expect({for (final i in lunch) i.name: i.category},
          {'Dal': 'Veg', 'Special Gravy': 'Non-Veg'});
    });

    test('stacked Veg and Non-Veg tables are merged, not rotated', () {
      final menus = _parser.parse([
        ['January 2027', '', ''],
        ['VEG MENU', '', ''],
        ['Day', 'Lunch', 'Dinner'],
        ['Monday', 'Dal', 'Paneer'],
        ['NON-VEG MENU', '', ''],
        ['Day', 'Lunch', 'Dinner'],
        ['Monday', 'Chicken Curry', 'Egg Curry'],
      ]);
      expect(_flat(menus)['2027-01-11 lunch'], 'Dal, Chicken Curry');
      expect(menus, hasLength(4));
    });

    test('serving times work as headings and are never dishes', () {
      final menus = _parser.parse([
        ['January 2027', '', '', '', ''],
        ['Date', '7:30-9:00 AM', '12:30-2:00 PM', '5:00-6:00 PM', '7:30-9:00 PM'],
        ['1', 'Idli', 'Rice', 'Samosa', 'Roti'],
      ]);
      expect(_flat(menus), {
        '2027-01-01 breakfast': 'Idli',
        '2027-01-01 lunch': 'Rice',
        '2027-01-01 snacks': 'Samosa',
        '2027-01-01 dinner': 'Roti',
      });
    });

    test('notes after the table are not imported', () {
      final menus = _parser.parse([
        ['January 2027', '', ''],
        ['Date', 'Breakfast', 'Lunch'],
        ['1', 'Idli', 'Rice'],
        ['', 'MESS SERVICE INSTRUCTIONS', ''],
        ['', '1. Curd must be served daily', ''],
      ]);
      expect(_flat(menus),
          {'2027-01-01 breakfast': 'Idli', '2027-01-01 lunch': 'Rice'});
    });
  });

  group('days across the top', () {
    test('weekdays, with a meal spread over several rows', () {
      final menus = _parser.parse([
        ['January 2027', for (final _ in _days) ''],
        ['Meal', ..._days],
        for (final m in _meals) ...[
          [m, for (final d in _days) _dish(d, m)],
          ['', for (final _ in _days) 'Tea/Coffee'],
        ],
      ]);
      expect(menus, hasLength(31));
      expect(_flat(menus)['2027-01-05 snacks'], 'Tue S Curry, Tea, Coffee');
    });

    test('a weekday row above a date row', () {
      final menus = _parser.parse([
        ['', 'Monday', 'Tuesday'],
        ['', '4/1/2027', '5/1/2027'],
        ['Breakfast', 'Idli', 'Dosa'],
        ['Dinner', 'Roti', 'Rice'],
      ]);
      expect(_flat(menus), {
        '2027-01-04 breakfast': 'Idli',
        '2027-01-04 dinner': 'Roti',
        '2027-01-05 breakfast': 'Dosa',
        '2027-01-05 dinner': 'Rice',
      });
    });

    test('meal names as banner rows', () {
      final menus = _parser.parse([
        ['Items', '4 Jan 2027', '5 Jan 2027'],
        ['BREAKFAST', '', ''],
        ['Main', 'Idli', 'Dosa'],
        ['DINNER', '', ''],
        ['Main', 'Roti', 'Rice'],
      ]);
      expect(_flat(menus)['2027-01-05 dinner'], 'Rice');
      expect(_flat(menus)['2027-01-05 breakfast'], 'Dosa');
    });
  });

  test('one row per day and meal', () {
    final menus = _parser.parse([
      ['Day', 'Meal', 'Items'],
      ['1 January 2027', 'Breakfast', 'Idli, Sambar'],
      ['', 'Lunch', 'Rice'],
      ['2 January 2027', 'Breakfast', 'Dosa'],
      ['', 'Lunch', 'Roti'],
    ]);
    expect(_flat(menus), {
      '2027-01-01 breakfast': 'Idli, Sambar',
      '2027-01-01 lunch': 'Rice',
      '2027-01-02 breakfast': 'Dosa',
      '2027-01-02 lunch': 'Roti',
    });
  });

  test('free-form list', () {
    final menus = _parser.parse([
      for (final line in [
        'Menu January 2027',
        'Monday:',
        'Breakfast: Idli, Sambar',
        'Lunch',
        'Rice',
        'Dal',
        'Tuesday',
        'Breakfast - Dosa',
      ])
        [line],
    ]);
    expect(_flat(menus)['2027-01-04 breakfast'], 'Idli, Sambar');
    expect(_flat(menus)['2027-01-04 lunch'], 'Rice, Dal');
    expect(_flat(menus)['2027-01-05 breakfast'], 'Dosa');
  });

  group('month and year', () {
    List<List<String>> grid(String title, String day) => [
          [title, '', ''],
          ['Day', 'Breakfast', 'Lunch'],
          [day, 'Idli', 'Rice'],
        ];

    test('a month without a year uses the year whose weekdays match', () {
      final parser = MenuTableParser(now: DateTime(2026, 11, 28));
      final menus = parser
          .parse(grid('MENU FOR THE MONTH OF DECEMBER', 'Tue\n1, 15, 29'));
      expect(_dates(menus), ['2026-12-01', '2026-12-15', '2026-12-29']);
    });

    test('January imported in December is next year', () {
      expect(_dates(_parser.parse(grid('MONTH OF JANUARY', '1-3'))),
          ['2027-01-01', '2027-01-02', '2027-01-03']);
    });

    test('the file name is used when the sheet names no month', () {
      final menus = _parser.parse(grid('Menu', '5'),
          nameHint: 'Final_Mess_Menu_February_2027.xlsx');
      expect(_dates(menus), ['2027-02-05']);
    });

    test('weekdays and day numbers identify an unnamed month', () {
      // 1 January 2027 is a Friday; 1 December 2026 is a Tuesday.
      expect(_dates(_parser.parse(grid('Menu', 'Fri 1, 15, 29'))),
          ['2027-01-01', '2027-01-15', '2027-01-29']);
    });
  });

  group('dishes', () {
    Map<String, String> read(String cell, {String day = '1'}) {
      final menus = _parser.parse([
        ['January 2027', '', ''],
        ['Date', 'Breakfast', 'Lunch'],
        [day, cell, 'Rice'],
      ]);
      return {for (final i in menus.first.meals.first.items) i.name: i.category};
    }

    test('dates in brackets limit a dish to those dates', () {
      const cell = 'Onion Dosa (15), Masala Dosa (1, 29) - 2 Pcs';
      expect(read(cell, day: '1, 15, 29').keys, ['Masala Dosa - 2 Pcs']);
      expect(read(cell, day: '15, 1, 29').keys, ['Masala Dosa - 2 Pcs']);
      expect(read('Vada (8 Pcs), Tea', day: '1, 8').keys, ['Vada (8 Pcs)', 'Tea']);
    });

    test('commas inside brackets do not split a dish', () {
      expect(read('Medu Vada (3 big, or 4 small)').keys,
          ['Medu Vada (3 Big, Or 4 Small)']);
    });

    test('non-veg spellings are recognised and egg-less is veg', () {
      expect(
        read('Masala Omlet, Omlete, Paneer Bhurji (NV), Cake (Egg Less), '
            'Eggless Cake, Veggie Roll, Boiled Egg, Eggplant Fry'),
        {
          'Masala Omlet': 'Non-Veg',
          'Omlete': 'Non-Veg',
          'Paneer Bhurji (NV)': 'Non-Veg',
          'Cake (Egg Less)': 'Veg',
          'Eggless Cake': 'Veg',
          'Veggie Roll': 'Veg',
          'Boiled Egg': 'Non-Veg',
          'Eggplant Fry': 'Veg',
        },
      );
    });
  });

  test('text that is not a menu gives nothing', () {
    expect(_parser.parse([]), isEmpty);
    expect(
        _parser.parse([
          ['Name', 'Room', 'Phone'],
          ['Asha', '12', '555'],
          ['Ravi', '14', '556'],
        ]),
        isEmpty);
  });

  group('Excel files', () {
    Future<List<DailyMenu>> import(Map<String, String> files) async {
      final archive = Archive();
      files.forEach((name, text) {
        final data = utf8.encode(text);
        archive.addFile(ArchiveFile(name, data.length, data));
      });
      final dir = await Directory.systemTemp.createTemp('menu');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/menu.xlsx');
      await file.writeAsBytes(ZipEncoder().encode(archive)!);
      final result = await ExcelExtractorService(now: DateTime(2026, 12, 25))
          .extractFromExcel(file.path);
      expect(result.error, isNull);
      return result.parsedMenus;
    }

    String cell(String ref, String text) =>
        '<c r="$ref" t="inlineStr"><is><t>$text</t></is></c>';
    String sheet(String rows, [String merges = '']) =>
        '<?xml version="1.0"?><worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><sheetData>$rows</sheetData>$merges</worksheet>';
    Map<String, String> workbook(Map<String, String> sheets) {
      final names = sheets.keys.toList();
      const main = 'http://schemas.openxmlformats.org/spreadsheetml/2006/main';
      const rel = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
      const type = 'application/vnd.openxmlformats-officedocument.spreadsheetml';
      return {
        '[Content_Types].xml':
            '<?xml version="1.0"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="xml" ContentType="application/xml"/><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Override PartName="/xl/workbook.xml" ContentType="$type.sheet.main+xml"/></Types>',
        '_rels/.rels':
            '<?xml version="1.0"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="$rel/officeDocument" Target="xl/workbook.xml"/></Relationships>',
        'xl/workbook.xml':
            '<?xml version="1.0"?><workbook xmlns="$main" xmlns:r="$rel"><sheets>${[
          for (var i = 0; i < names.length; i++)
            '<sheet name="${names[i]}" sheetId="${i + 1}" r:id="rId${i + 1}"/>'
        ].join()}</sheets></workbook>',
        // Absolute targets, as Google Sheets add-ons and scripts write them.
        'xl/_rels/workbook.xml.rels':
            '<?xml version="1.0"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">${[
          for (var i = 0; i < names.length; i++)
            '<Relationship Id="rId${i + 1}" Type="$rel/worksheet" Target="/xl/worksheets/sheet${i + 1}.xml"/>'
        ].join()}<Relationship Id="rId90" Type="$rel/styles" Target="/xl/styles.xml"/></Relationships>',
        // Format 14 is built in; declaring it again makes the package throw.
        'xl/styles.xml':
            '<?xml version="1.0"?><styleSheet xmlns="$main"><numFmts count="1"><numFmt numFmtId="14" formatCode="dd/mm/yyyy"/></numFmts><fonts count="1"><font/></fonts><fills count="1"><fill/></fills><borders count="1"><border/></borders><cellXfs count="2"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/><xf numFmtId="14" fontId="0" fillId="0" borderId="0"/></cellXfs></styleSheet>',
        for (var i = 0; i < names.length; i++)
          'xl/worksheets/sheet${i + 1}.xml': sheets[names[i]]!,
      };
    }

    test('formula dates and merged cells are read', () async {
      final menus = await import(workbook({
        'Menu': sheet(
          '<row r="1">${cell('A1', 'Date')}${cell('B1', 'Lunch')}${cell('D1', 'Dinner')}</row>'
          '<row r="2"><c r="A2" s="1"><v>46391</v></c>${cell('B2', 'Dal')}${cell('C2', 'Roti')}${cell('D2', 'Rice')}</row>'
          '<row r="3"><c r="A3" s="1"><f>A2+1</f><v>46392</v></c>${cell('B3', 'Rajma')}${cell('C3', 'Naan')}${cell('D3', 'Poha')}</row>',
          '<mergeCells count="1"><mergeCell ref="B1:C1"/></mergeCells>',
        ),
      }));
      expect(_flat(menus), {
        '2027-01-04 lunch': 'Dal, Roti',
        '2027-01-04 dinner': 'Rice',
        '2027-01-05 lunch': 'Rajma, Naan',
        '2027-01-05 dinner': 'Poha',
      });
    });

    test('cells with partly formatted text are read in full', () async {
      final files = workbook({
        'Menu': sheet(
          '<row r="1">${cell('A1', 'Date')}${cell('B1', 'Breakfast')}${cell('C1', 'Lunch')}</row>'
          '<row r="2">${cell('A2', '1 Jan 2027')}<c r="B2" t="s"><v>0</v></c>${cell('C2', 'Rice')}</row>',
        ),
      });
      files['xl/sharedStrings.xml'] =
          '<?xml version="1.0"?><sst xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" count="1" uniqueCount="1"><si><r><t>Bread+</t></r><r><rPr><b/></rPr><t>Peanut Butter</t></r></si></sst>';
      files['xl/_rels/workbook.xml.rels'] =
          files['xl/_rels/workbook.xml.rels']!.replaceFirst('</Relationships>',
              '<Relationship Id="rId91" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/sharedStrings" Target="sharedStrings.xml"/></Relationships>');
      expect(_flat(await import(files))['2027-01-01 breakfast'],
          'Bread+Peanut Butter');
    });

    test('only dishes unique to a Special sheet are marked Special', () async {
      String rows(String title, String dish) => sheet(
            '<row r="1">${cell('A1', title)}</row>'
            '<row r="2">${cell('A2', 'Date')}${cell('B2', 'Breakfast')}${cell('C2', 'Lunch')}</row>'
            '<row r="3">${cell('A3', '1 Jan 2027')}${cell('B3', dish)}${cell('C3', 'Rice')}</row>',
          );
      final menus = await import(workbook({
        'Special': rows('SPECIAL MESS MENU', 'Idli, Boiled Egg, Fresh Juice'),
        'Regular': rows('VEG AND NON-VEG MESS MENU', 'Idli, Boiled Egg'),
      }));
      final breakfast = menus.single.meals.first.items;
      expect({for (final i in breakfast) i.name: i.category},
          {'Idli': 'Veg', 'Boiled Egg': 'Non-Veg', 'Fresh Juice': 'Special'});
      expect(breakfast.map((i) => i.id).toSet(), hasLength(3));
    });
  });
}
