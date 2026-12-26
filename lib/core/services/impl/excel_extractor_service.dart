import 'dart:io';
import 'dart:typed_data';
import 'package:excel/excel.dart';
import '../../../models/models.dart';
import '../ocr_service.dart';
import 'menu_table_parser.dart';
import 'xlsx_repair.dart';

/// Extracts hostel-menu data from an Excel (.xlsx) file.
///
/// The `excel` package only supports the Open XML format (.xlsx).
/// Legacy .xls files are rejected with a user-friendly error message.
class ExcelExtractorService {
  ExcelExtractorService({DateTime? now}) : _parser = MenuTableParser(now: now);

  final MenuTableParser _parser;

  // ─── Public entry point ────────────────────────────────────────────────────

  /// Reads [excelPath] and returns an [OcrResult] containing the parsed menus.
  ///
  /// [onProgress] is called with human-readable status strings so the existing
  /// UploadScreen progress banner can display live feedback.
  Future<OcrResult> extractFromExcel(
    String excelPath, {
    void Function(String)? onProgress,
  }) async {
    final ext = excelPath.split('.').last.toLowerCase();
    if (ext == 'xls') {
      return OcrResult.failure(
        'Legacy .xls format is not supported. '
        'Please re-save the file as .xlsx in Excel or Google Sheets and try again.',
      );
    }

    onProgress?.call('Reading Excel file…');

    late final Uint8List bytes;
    try {
      bytes = await File(excelPath).readAsBytes();
    } catch (e) {
      return OcrResult.failure('Could not read file: $e');
    }

    late final Excel workbook;
    try {
      workbook = _decode(bytes);
    } catch (e) {
      return OcrResult.failure(
        'Failed to open Excel file. '
        'Make sure the file is a valid .xlsx workbook. ($e)',
      );
    }

    final sheetNames = workbook.tables.keys.toList();
    if (sheetNames.isEmpty) {
      return OcrResult.failure('The workbook contains no worksheets.');
    }

    onProgress?.call('Detecting menu worksheet…');

    // Parse every non-empty sheet and MERGE results.
    // Sheets are treated as independent menu sources (e.g. Veg vs Special).
    // Same date from two sheets gets meals combined rather than duplicated.
    // Sheet names never decide the structure, only whether a sheet is the
    // "Special" menu that extends the regular one.
    final sheetMenusByCategory = <(bool, List<DailyMenu>)>[];
    final List<DailyMenu> allMenus = [];
    final StringBuffer rawBuf = StringBuffer();
    String diagSheetName = sheetNames.first;
    List<List<String>> diagGrid = [];

    for (final name in sheetNames) {
      final sheet = workbook.tables[name];
      if (sheet == null || sheet.rows.isEmpty) continue;

      onProgress?.call('Parsing sheet "$name"…');
      final grid = _buildGrid(sheet);
      if (grid.every((r) => r.every((c) => c.isEmpty))) continue;

      rawBuf.writeln(_gridToText(grid));
      final sheetMenus =
          _parser.parse(grid, nameHint: '$name ${_fileName(excelPath)}');

      if (sheetMenus.isNotEmpty) {
        sheetMenusByCategory.add((_isSpecialSheet(name, grid), sheetMenus));
      } else if (diagGrid.isEmpty) {
        // Preserve the first failing sheet for diagnostics.
        diagSheetName = name;
        diagGrid = grid;
      }
    }

    // Regular sheets go first, so dishes a special sheet repeats keep their
    // Veg or Non-Veg label and only its extras are marked Special.
    final hasRegular = sheetMenusByCategory.any((s) => !s.$1);
    for (final special in [false, true]) {
      for (final (isSpecial, menus) in sheetMenusByCategory) {
        if (isSpecial != special) continue;
        for (final menu in menus) {
          final incoming = special && hasRegular ? _asSpecial(menu) : menu;
          final idx = allMenus.indexWhere((m) => m.date == incoming.date);
          if (idx < 0) {
            allMenus.add(incoming);
          } else {
            allMenus[idx] = _mergeMenus(allMenus[idx], incoming);
          }
        }
      }
    }

    if (allMenus.isNotEmpty) {
      allMenus.sort((a, b) => a.date.compareTo(b.date));
      onProgress?.call('Finalizing import…');
      return OcrResult(
        rawText: rawBuf.toString().trim(),
        parsedMenus: allMenus,
        success: true,
      );
    }

    // ── Nothing parsed — return structured diagnostics ─────────────────────
    if (diagGrid.isEmpty) {
      final s = workbook.tables[sheetNames.first];
      diagGrid = (s != null && s.rows.isNotEmpty) ? _buildGrid(s) : [];
      diagSheetName = sheetNames.first;
    }
    return OcrResult.failure(_buildDiagnostics(diagSheetName, diagGrid));
  }

  /// Opens the workbook, first normalising details the `excel` package cannot
  /// read. Falls back to the untouched file if that fails.
  Excel _decode(Uint8List bytes) {
    try {
      return Excel.decodeBytes(XlsxRepair.normalise(bytes));
    } catch (_) {
      return Excel.decodeBytes(bytes);
    }
  }

  String _fileName(String path) => path.split(RegExp(r'[/\\]')).last;

  bool _isSpecialSheet(String name, List<List<String>> grid) {
    final titles = grid.take(3).expand((r) => r).where((c) => c.isNotEmpty);
    return [name, ...titles.take(1)]
        .any((t) => Category.inHeading(t) == Category.special);
  }

  DailyMenu _asSpecial(DailyMenu menu) => menu.copyWith(
        meals: [
          for (final meal in menu.meals)
            meal.copyWith(items: [
              for (final item in meal.items)
                item.copyWith(category: Category.special),
            ]),
        ],
      );

  // ─── Multi-sheet merge ────────────────────────────────────────────────────

  /// Merges [incoming] meals into [base] for the same date.
  /// Items are deduplicated by name (case-insensitive) per meal type.
  DailyMenu _mergeMenus(DailyMenu base, DailyMenu incoming) {
    final merged = List<Meal>.from(base.meals);
    for (final inMeal in incoming.meals) {
      final idx = merged.indexWhere((m) => m.type == inMeal.type);
      if (idx < 0) {
        merged.add(inMeal);
      } else {
        final combined = List<FoodItem>.from(merged[idx].items);
        for (final item in inMeal.items) {
          if (!combined.any((e) => e.name.toLowerCase() == item.name.toLowerCase())) {
            // Ids are positional, so an added dish needs the next free one.
            combined.add(FoodItem(
              id: '${base.date}_${inMeal.type.name}_${combined.length}',
              name: item.name,
              isVegetarian: item.isVegetarian,
              category: item.category,
            ));
          }
        }
        merged[idx] = merged[idx].copyWith(items: combined);
      }
    }
    return base.copyWith(meals: merged);
  }

  // ─── Diagnostics ───────────────────────────────────────────────────────────

  String _buildDiagnostics(String sheetName, List<List<String>> grid) {
    final buf = StringBuffer();
    buf.writeln('Could not detect a menu table in worksheet "$sheetName".');
    buf.writeln('Rows: ${grid.length}  '
        'Cols: ${grid.isEmpty ? 0 : grid[0].length}');

    buf.writeln('\nFirst non-empty rows:');
    int shown = 0;
    for (final row in grid) {
      final cells = row.where((c) => c.isNotEmpty).toList();
      if (cells.isEmpty) continue;
      buf.writeln('  ${cells.join(' | ')}');
      if (++shown >= 8) break;
    }

    buf.writeln('\nPossible header rows detected:');
    bool anyHeader = false;
    for (int r = 0; r < grid.length && r < 30; r++) {
      final row = grid[r];
      final mealCount = _countMealKeywordsInRow(row);
      final dateCount = _countDayLabelsInRow(row);
      if (mealCount > 0 || dateCount > 0) {
        final cells = row.where((c) => c.isNotEmpty).toList();
        buf.writeln('  Row ${r + 1}: ${cells.join(' | ')}'
            '  [meal-keywords: $mealCount, day-labels: $dateCount]');
        anyHeader = true;
      }
    }
    if (!anyHeader) buf.writeln('  (none found in first 30 rows)');

    return buf.toString().trim();
  }

  int _countMealKeywordsInRow(List<String> row) {
    int count = 0;
    for (final cell in row) {
      if (MealLabel.tryParse(cell) != null) count++;
    }
    return count;
  }

  int _countDayLabelsInRow(List<String> row) {
    int count = 0;
    for (final cell in row) {
      if (DayLabel.tryParse(cell) != null) count++;
    }
    return count;
  }

  // ─── Grid building ─────────────────────────────────────────────────────────

  List<List<String>> _buildGrid(Sheet sheet) {
    final rows = sheet.rows;
    if (rows.isEmpty) return [];

    final int rowCount = rows.length;
    final int colCount = rows.fold<int>(
      0,
      (max, row) => row.length > max ? row.length : max,
    );

    final grid = List.generate(
      rowCount,
      (_) => List<String>.filled(colCount, '', growable: true),
      growable: false,
    );

    for (int r = 0; r < rowCount; r++) {
      final row = rows[r];
      for (int c = 0; c < row.length; c++) {
        final cell = row[c];
        if (cell == null) continue;
        final text = _cellText(cell);
        if (text.isEmpty) continue;
        grid[r][c] = text;
      }
    }

    _fillMergedCells(sheet, grid);
    return grid;
  }

  /// Copies a merged cell's text into every cell it covers, so a heading over
  /// two columns, or a dish spanning several days, applies to all of them.
  void _fillMergedCells(Sheet sheet, List<List<String>> grid) {
    for (final range in sheet.spannedItems) {
      final corners = range.split(':');
      if (corners.length != 2) continue;
      final start = CellIndex.indexByString(corners[0]);
      final end = CellIndex.indexByString(corners[1]);
      if (start.rowIndex >= grid.length) continue;
      final first = grid[start.rowIndex];
      if (start.columnIndex >= first.length) continue;
      final text = first[start.columnIndex];
      if (text.isEmpty) continue;
      for (var r = start.rowIndex; r <= end.rowIndex && r < grid.length; r++) {
        for (var c = start.columnIndex;
            c <= end.columnIndex && c < grid[r].length;
            c++) {
          grid[r][c] = text;
        }
      }
    }
  }

  String _cellText(Data cell) {
    final v = cell.value;
    if (v == null) return '';
    return switch (v) {
      TextCellValue()     => v.value.toString().trim(),
      IntCellValue()      => v.value.toString(),
      DoubleCellValue()   => _formatDouble(v.value),
      BoolCellValue()     => v.value ? 'TRUE' : 'FALSE',
      DateCellValue()     =>
          '${v.day.toString().padLeft(2, '0')}/'
          '${v.month.toString().padLeft(2, '0')}/'
          '${v.year}',
      DateTimeCellValue() =>
          '${v.day.toString().padLeft(2, '0')}/'
          '${v.month.toString().padLeft(2, '0')}/'
          '${v.year}',
      FormulaCellValue()  => v.formula.trim(),
      TimeCellValue()     => '${v.hour}:${v.minute.toString().padLeft(2, '0')}',
    };
  }

  String _formatDouble(double d) {
    if (d == d.truncateToDouble()) return d.toInt().toString();
    return d.toStringAsFixed(2);
  }

  String _gridToText(List<List<String>> grid) {
    return grid
        .map((row) => row.where((c) => c.isNotEmpty).join(' | '))
        .where((line) => line.isNotEmpty)
        .join('\n');
  }
}
