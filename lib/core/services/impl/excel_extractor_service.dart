import 'dart:io';
import 'dart:typed_data';
import 'package:excel/excel.dart';
import '../../../models/models.dart';
import '../../utils/date_utils.dart';
import '../ocr_service.dart';

/// Extracts hostel-menu data from an Excel (.xlsx) file.
///
/// The `excel` package only supports the Open XML format (.xlsx).
/// Legacy .xls files are rejected with a user-friendly error message.
class ExcelExtractorService {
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
      workbook = Excel.decodeBytes(bytes);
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
    // Sheet names are never used to determine structure.
    final List<DailyMenu> allMenus = [];
    final StringBuffer rawBuf = StringBuffer();
    String diagSheetName = sheetNames.first;
    List<List<String>> diagGrid = [];

    for (final name in sheetNames) {
      final sheet = workbook.tables[name];
      if (sheet == null || sheet.rows.isEmpty) continue;

      onProgress?.call('Parsing sheet "$name"…');
      final grid = _buildGrid(sheet.rows);
      if (grid.every((r) => r.every((c) => c.isEmpty))) continue;

      rawBuf.writeln(_gridToText(grid));
      final sheetMenus = _parseMenuGrid(grid);

      if (sheetMenus.isNotEmpty) {
        for (final incoming in sheetMenus) {
          final idx = allMenus.indexWhere((m) => m.date == incoming.date);
          if (idx < 0) {
            allMenus.add(incoming);
          } else {
            allMenus[idx] = _mergeMenus(allMenus[idx], incoming);
          }
        }
      } else {
        // Preserve the first failing sheet for diagnostics.
        if (diagGrid.isEmpty) {
          diagSheetName = name;
          diagGrid = grid;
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
      diagGrid = (s != null && s.rows.isNotEmpty) ? _buildGrid(s.rows) : [];
      diagSheetName = sheetNames.first;
    }
    return OcrResult.failure(_buildDiagnostics(diagSheetName, diagGrid));
  }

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
            combined.add(item);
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
      final dateCount = _countDateKeywordsInRow(row);
      if (mealCount > 0 || dateCount > 0) {
        final cells = row.where((c) => c.isNotEmpty).toList();
        buf.writeln('  Row ${r + 1}: ${cells.join(' | ')}'
            '  [meal-keywords: $mealCount, date-keywords: $dateCount]');
        anyHeader = true;
      }
    }
    if (!anyHeader) buf.writeln('  (none found in first 30 rows)');

    return buf.toString().trim();
  }

  int _countMealKeywordsInRow(List<String> row) {
    int count = 0;
    for (final cell in row) {
      if (_tryParseMealType(cell) != null) count++;
    }
    return count;
  }

  int _countDateKeywordsInRow(List<String> row) {
    int count = 0;
    for (final cell in row) {
      final lower = cell.toLowerCase().trim();
      if (_dateKeywords.any((k) => lower == k || lower.startsWith(k))) count++;
    }
    return count;
  }

  // ─── Grid building ─────────────────────────────────────────────────────────

  List<List<String>> _buildGrid(List<List<Data?>> rows) {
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

    return grid;
  }

  String _cellText(Data cell) {
    final v = cell.value;
    if (v == null) return '';
    return switch (v) {
      TextCellValue()     => (v.value.text ?? '').trim(),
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

  // ─── Meal / Date keyword maps ──────────────────────────────────────────────

  static const _mealKeywords = {
    MealType.breakfast: [
      'breakfast', 'morning', 'bf', 'break fast', 'break-fast',
    ],
    MealType.lunch: [
      'lunch', 'afternoon', 'ln', 'mid day', 'midday', 'mid-day',
    ],
    MealType.snacks: [
      'snack', 'snacks', 'evening', 'tea', 'high tea', 'sn', 'eve',
      'snack time', 'evening snack',
    ],
    MealType.dinner: [
      'dinner', 'supper', 'night', 'dn',
    ],
  };

  static const _dateKeywords = [
    'date', 'day', 'sl', 'sl.no', 's.no', 'no', 'sr', 'sr.no',
    'serial', 'week', 'dated',
  ];

  // ─── Master parse dispatcher ───────────────────────────────────────────────

  /// Tries three layout strategies in preference order:
  ///   1. Horizontal table — meal types as columns, days as rows
  ///   2. Transposed table — dates as columns, meal types as rows
  ///   3. Vertical scan   — free-form, date/meal headers mixed in rows
  List<DailyMenu> _parseMenuGrid(List<List<String>> grid) {
    final h = _parseHorizontalTable(grid);
    if (h.isNotEmpty) return h;

    final t = _parseTransposedTable(grid);
    if (t.isNotEmpty) return t;

    return _parseVerticalScan(grid);
  }

  // ── Strategy 1: Horizontal table with vertical-grouping (continuation rows) ─
  //
  // Handles the actual VIT-AP layout and similar hostel formats:
  //
  //   Row N  : Day | Breakfast | Lunch | Snacks | Dinner   ← header
  //   Row N+1: "Sat\n1,15,29" | A | B | C | D             ← new group
  //   Row N+2: ""              | E | F |   | G             ← continuation
  //   Row N+3: ""              | H | I |   | J             ← continuation
  //
  // When the Day column is blank the row belongs to the PREVIOUS date group.
  // A Day cell like "Sat\n1, 15, 29" expands to three dates using month/year
  // inferred from anywhere in the sheet (e.g. a title cell "August 2026").

  List<DailyMenu> _parseHorizontalTable(List<List<String>> grid) {
    // ── 1. Locate header row ──────────────────────────────────────────────
    int headerRow = -1;
    Map<MealType, int> mealCols = {};
    int dayCol = -1;

    for (int r = 0; r < grid.length && r < 30; r++) {
      final row = grid[r];
      final Map<MealType, int> found = {};
      int dc = -1;

      for (int c = 0; c < row.length; c++) {
        final cell = row[c].toLowerCase().trim();
        if (cell.isEmpty) continue;

        if (_dateKeywords.any((k) => cell == k || cell.startsWith(k))) dc = c;

        for (final entry in _mealKeywords.entries) {
          if (entry.value.any((k) => _cellMatchesMealKeyword(cell, k))) {
            found[entry.key] = c;
          }
        }
      }

      if (found.length >= 2 || (found.length >= 1 && dc >= 0)) {
        headerRow = r;
        mealCols = found;
        dayCol = dc;
        break;
      }
    }

    if (headerRow < 0 || mealCols.isEmpty) return [];

    // ── 2. Infer month/year from the whole sheet for day-number resolution ─
    final ctx = _inferMonthYear(grid);

    // ── 3. Walk data rows, carrying the current date group forward ────────
    final Map<String, _DayBuilder> builders = {};
    List<String> currentDateKeys = []; // ISO dates for current group

    for (int r = headerRow + 1; r < grid.length; r++) {
      final row = grid[r];

      // Entirely blank row — skip without resetting the date group.
      if (row.every((c) => c.trim().isEmpty)) continue;

      // Read the Day column (or empty string when there is none).
      final dayCellRaw =
          (dayCol >= 0 && dayCol < row.length) ? row[dayCol].trim() : '';

      if (dayCellRaw.isNotEmpty) {
        // Non-blank Day cell → start a new date group.
        final keys = _parseDayCell(dayCellRaw, ctx);
        if (keys.isNotEmpty) {
          currentDateKeys = keys;
          for (final k in currentDateKeys) {
            builders.putIfAbsent(k, () => _DayBuilder(k));
          }
        } else if (dayCol < 0) {
          // No dedicated Day column: scan all cells for a parseable date.
          for (int c = 0; c < row.length; c++) {
            final iso = _parseIsoDate(row[c]);
            if (iso != null) {
              currentDateKeys = [iso];
              builders.putIfAbsent(iso, () => _DayBuilder(iso));
              break;
            }
          }
        }
        // If we still have no keys this cell is not a date — fall through
        // and treat as a continuation row if currentDateKeys is already set.
      }
      // Blank Day cell → continuation of previous group (do nothing to keys).

      if (currentDateKeys.isEmpty) continue;

      // Add meal items to every date in the current group.
      for (final entry in mealCols.entries) {
        final col = entry.value;
        if (col >= row.length) continue;
        final cellValue = row[col].trim();
        if (cellValue.isEmpty) continue;
        for (final dateKey in currentDateKeys) {
          _addItemsFromCell(builders[dateKey]!, entry.key, cellValue);
        }
      }
    }

    return _buildSorted(builders);
  }

  // ── Month/year context inference ──────────────────────────────────────────

  /// Scans every cell in [grid] for a pattern like "August 2026" or "Aug-2026"
  /// and returns the first (month, year) found.
  /// Falls back to the current calendar month/year so parsing never blocks.
  _MonthYear _inferMonthYear(List<List<String>> grid) {
    final re = RegExp(r'([A-Za-z]+)[\s\-]+?(\d{4})', caseSensitive: false);
    for (final row in grid) {
      for (final cell in row) {
        final m = re.firstMatch(cell.trim());
        if (m != null) {
          final month = _monthFromName(m.group(1)!);
          final year  = int.tryParse(m.group(2)!);
          if (month > 0 && year != null) return _MonthYear(month, year);
        }
      }
    }
    final now = DateTime.now();
    return _MonthYear(now.month, now.year);
  }

  // ── Day-cell multi-date parser ────────────────────────────────────────────

  /// Parses a Day column cell that may contain:
  ///   • A full date  (dd/MM/yyyy, "1 August 2026", etc.)  → single date
  ///   • "Sat\n1, 15, 29"                                   → three dates
  ///   • "Mon 3"                                            → one date
  ///   • A bare day number "3"                              → one date
  ///
  /// All dates are resolved against [ctx] (inferred month/year).
  /// Returns an empty list when the cell cannot be interpreted as a date.
  List<String> _parseDayCell(String raw, _MonthYear ctx) {
    final s = raw.trim();
    if (s.isEmpty) return [];

    // Full parseable date?
    final full = _parseIsoDate(s);
    if (full != null) return [full];

    // Strip weekday tokens (Mon, Tue … Sun, Monday … Sunday).
    const weekdays = [
      'monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', 'sunday',
      'mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun',
    ];
    String stripped = s.toLowerCase();
    for (final wd in weekdays) {
      stripped = stripped.replaceAll(RegExp('\\b$wd\\b'), ' ');
    }

    // Strip month names (they carry the month from ctx already).
    const monthNames = [
      'january','february','march','april','may','june',
      'july','august','september','october','november','december',
      'jan','feb','mar','apr','jun','jul','aug','sep','oct','nov','dec',
    ];
    for (final mn in monthNames) {
      stripped = stripped.replaceAll(RegExp('\\b$mn\.?\\b', caseSensitive: false), ' ');
    }

    // Collect all remaining 1- or 2-digit numbers as day numbers.
    final dayNums = RegExp(r'\b(\d{1,2})\b')
        .allMatches(stripped)
        .map((m) => int.tryParse(m.group(1)!))
        .where((d) => d != null && d >= 1 && d <= 31)
        .cast<int>()
        .toList();

    if (dayNums.isEmpty) return [];

    final results = <String>[];
    for (final day in dayNums) {
      if (_validDate(ctx.year, ctx.month, day)) {
        results.add(MealDateUtils.toIso(DateTime(ctx.year, ctx.month, day)));
      }
    }
    return results;
  }

  // ── Strategy 2: Transposed table ──────────────────────────────────────────

  List<DailyMenu> _parseTransposedTable(List<List<String>> grid) {
    int dateHeaderRow = -1;
    List<int> dateCols = [];

    for (int r = 0; r < grid.length && r < 30; r++) {
      final row = grid[r];
      final List<int> parsedDateCols = [];

      for (int c = 1; c < row.length; c++) {
        final cell = row[c].trim();
        if (cell.isEmpty) continue;
        if (_parseIsoDate(cell) != null) parsedDateCols.add(c);
      }

      if (parsedDateCols.length >= 2) {
        dateHeaderRow = r;
        dateCols = parsedDateCols;
        break;
      }
    }

    if (dateHeaderRow < 0 || dateCols.isEmpty) return [];

    final Map<int, String> colToDate = {};
    for (final c in dateCols) {
      final iso = _parseIsoDate(grid[dateHeaderRow][c]);
      if (iso != null) colToDate[c] = iso;
    }
    if (colToDate.isEmpty) return [];

    final Map<String, _DayBuilder> builders = {};

    for (int r = dateHeaderRow + 1; r < grid.length; r++) {
      final row = grid[r];
      if (row.every((c) => c.trim().isEmpty)) continue;

      final mealCell =
          row.firstWhere((c) => c.trim().isNotEmpty, orElse: () => '');
      final meal = _tryParseMealType(mealCell);
      if (meal == null) continue;

      for (final entry in colToDate.entries) {
        final col = entry.key;
        final isoDate = entry.value;
        if (col >= row.length) continue;
        final cellValue = row[col].trim();
        if (cellValue.isEmpty) continue;
        final builder =
            builders.putIfAbsent(isoDate, () => _DayBuilder(isoDate));
        _addItemsFromCell(builder, meal, cellValue);
      }
    }

    return _buildSorted(builders);
  }

  // ── Strategy 3: Vertical scan ─────────────────────────────────────────────

  List<DailyMenu> _parseVerticalScan(List<List<String>> grid) {
    final Map<String, _DayBuilder> builders = {};
    List<String> currentDates = [];
    MealType? currentMeal;

    for (final row in grid) {
      final rowText =
          row.where((c) => c.trim().isNotEmpty).join(' ').trim();
      if (rowText.isEmpty) continue;

      final parsedDates = _parseDatesFromText(rowText);
      if (parsedDates.isNotEmpty) {
        currentDates =
            parsedDates.map((d) => MealDateUtils.toIso(d)).toList();
        for (final d in currentDates) {
          builders.putIfAbsent(d, () => _DayBuilder(d));
        }
        currentMeal = null;
        continue;
      }

      if (currentDates.isEmpty) continue;

      final firstCell =
          row.firstWhere((c) => c.trim().isNotEmpty, orElse: () => '');
      final detectedMeal = _tryParseMealType(firstCell);
      if (detectedMeal != null) {
        currentMeal = detectedMeal;
        final firstIdx = row.indexOf(firstCell);
        final items = row
            .skip(firstIdx + 1)
            .where((c) => c.trim().isNotEmpty)
            .expand((c) => _splitItems(c))
            .toList();
        if (items.isNotEmpty) {
          for (final d in currentDates) {
            final b = builders[d]!;
            for (final item in items) {
              b.addItem(currentMeal, item);
            }
          }
        }
        continue;
      }

      if (currentMeal != null) {
        final items = row
            .where((c) => c.trim().isNotEmpty)
            .expand((c) => _splitItems(c))
            .toList();
        for (final d in currentDates) {
          final b = builders[d]!;
          for (final item in items) {
            b.addItem(currentMeal, item);
          }
        }
      }
    }

    return _buildSorted(builders);
  }

  // ─── Keyword matching ─────────────────────────────────────────────────────

  bool _cellMatchesMealKeyword(String cell, String keyword) {
    if (cell == keyword) return true;
    if (cell.startsWith('$keyword ') || cell.startsWith('$keyword-')) return true;
    final pattern =
        RegExp('(?:^|\\s)${RegExp.escape(keyword)}(?:\\s|\$|[^a-z])');
    return pattern.hasMatch(cell);
  }

  // ─── Helpers ───────────────────────────────────────────────────────────────

  void _addItemsFromCell(_DayBuilder builder, MealType type, String cellText) {
    for (final item in _splitItems(cellText)) {
      builder.addItem(type, item);
    }
  }

  List<String> _splitItems(String text) {
    return text
        .split(RegExp(r'[,;\n/]+'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty && s.length > 1)
        .where((s) => !RegExp(r'^\d+$').hasMatch(s))
        .map((s) => s.replaceFirst(RegExp(r'^[-•·*]+\s*'), ''))
        .where((s) => s.isNotEmpty)
        .toList();
  }

  List<DailyMenu> _buildSorted(Map<String, _DayBuilder> builders) {
    final result = builders.values
        .map((b) => b.build())
        .where((m) => m.meals.isNotEmpty)
        .toList();
    result.sort((a, b) => a.date.compareTo(b.date));
    return result;
  }

  // ─── Date parsing ──────────────────────────────────────────────────────────

  String? _parseIsoDate(String raw) {
    final s = raw.trim();
    if (s.isEmpty) return null;

    final dmy = RegExp(r'^(\d{1,2})[/\-](\d{1,2})[/\-](\d{4})$').firstMatch(s);
    if (dmy != null) {
      final day   = int.parse(dmy.group(1)!);
      final month = int.parse(dmy.group(2)!);
      final year  = int.parse(dmy.group(3)!);
      if (_validDate(year, month, day)) {
        return MealDateUtils.toIso(DateTime(year, month, day));
      }
    }

    final iso = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(s);
    if (iso != null) {
      final year  = int.parse(iso.group(1)!);
      final month = int.parse(iso.group(2)!);
      final day   = int.parse(iso.group(3)!);
      if (_validDate(year, month, day)) {
        return MealDateUtils.toIso(DateTime(year, month, day));
      }
    }

    final dates = _parseDatesFromText(s);
    if (dates.isNotEmpty) return MealDateUtils.toIso(dates.first);

    return null;
  }

  bool _validDate(int year, int month, int day) =>
      year >= 2000 && year <= 2100 &&
      month >= 1 && month <= 12 &&
      day >= 1 && day <= 31;

  List<DateTime> _parseDatesFromText(String text) {
    final results = <DateTime>[];
    final cleaned = text.trim();

    final patterns = [
      RegExp(r'(\d{1,2})\s+([A-Za-z]+)\s+(\d{4})', caseSensitive: false),
      RegExp(r'([A-Za-z]+)\s+(\d{1,2})(?:,?\s+(\d{4}))?', caseSensitive: false),
    ];

    for (final pat in patterns) {
      for (final m in pat.allMatches(cleaned)) {
        DateTime? parsed;
        try {
          if (pat.pattern.startsWith(r'(\d')) {
            final day   = int.parse(m.group(1)!);
            final month = _monthFromName(m.group(2)!);
            final year  = int.tryParse(m.group(3) ?? '') ?? DateTime.now().year;
            if (month > 0 && _validDate(year, month, day)) {
              parsed = DateTime(year, month, day);
            }
          } else {
            final month = _monthFromName(m.group(1)!);
            final day   = int.parse(m.group(2)!);
            final year  = int.tryParse(m.group(3) ?? '') ?? DateTime.now().year;
            if (month > 0 && _validDate(year, month, day)) {
              parsed = DateTime(year, month, day);
            }
          }
        } catch (_) {}
        if (parsed != null) results.add(parsed);
      }
      if (results.isNotEmpty) break;
    }
    return results;
  }

  int _monthFromName(String name) {
    const months = {
      'jan': 1, 'feb': 2, 'mar': 3, 'apr': 4,
      'may': 5, 'jun': 6, 'jul': 7, 'aug': 8,
      'sep': 9, 'oct': 10, 'nov': 11, 'dec': 12,
    };
    if (name.length < 3) return 0;
    return months[name.toLowerCase().substring(0, 3)] ?? 0;
  }

  MealType? _tryParseMealType(String text) {
    final lower = text.toLowerCase().trim();
    if (lower.isEmpty) return null;
    for (final entry in _mealKeywords.entries) {
      if (entry.value.any((k) => _cellMatchesMealKeyword(lower, k))) {
        return entry.key;
      }
    }
    return null;
  }
}

// ─── Month/year context value ─────────────────────────────────────────────────

class _MonthYear {
  final int month;
  final int year;
  const _MonthYear(this.month, this.year);
}

// ─── Internal builder ─────────────────────────────────────────────────────────

class _DayBuilder {
  final String date;
  final Map<MealType, List<String>> _items = {};

  static const _defaultHours = {
    MealType.breakfast: 7,
    MealType.lunch: 12,
    MealType.snacks: 17,
    MealType.dinner: 20,
  };
  static const _defaultMinutes = {
    MealType.breakfast: 30,
    MealType.lunch: 30,
    MealType.snacks: 0,
    MealType.dinner: 0,
  };

  _DayBuilder(this.date);

  void addItem(MealType type, String name) {
    final clean = _toTitleCase(name.trim());
    if (clean.isEmpty) return;
    final list = _items.putIfAbsent(type, () => []);
    final lowerClean = clean.toLowerCase();
    if (list.any((existing) => existing.toLowerCase() == lowerClean)) return;
    list.add(clean);
  }

  DailyMenu build() {
    final meals = <Meal>[];
    for (final type in MealType.values) {
      final names = _items[type];
      if (names == null || names.isEmpty) continue;

      final items = names.asMap().entries.map((e) {
        final isVeg = !_isNonVeg(e.value);
        return FoodItem(
          id: '${date}_${type.name}_${e.key}',
          name: e.value,
          isVegetarian: isVeg,
          category: isVeg ? 'Veg' : 'Non-Veg',
        );
      }).toList();

      meals.add(Meal(
        id: '${date}_${type.name}',
        type: type,
        date: date,
        hour: _defaultHours[type]!,
        minute: _defaultMinutes[type]!,
        items: items,
        isReminderEnabled: true,
      ));
    }
    return DailyMenu(date: date, meals: meals);
  }

  bool _isNonVeg(String name) {
    final l = name.toLowerCase();
    return l.contains('egg') ||
        l.contains('chicken') ||
        l.contains('fish') ||
        l.contains('mutton') ||
        l.contains('omelette') ||
        l.contains('meat') ||
        l.contains('prawn');
  }

  String _toTitleCase(String s) {
    if (s.isEmpty) return s;
    return s.split(' ').map((w) {
      if (w.isEmpty) return w;
      return w[0].toUpperCase() + w.substring(1).toLowerCase();
    }).join(' ');
  }
}
