import 'dart:math' as math;

import '../../../models/models.dart';
import '../../utils/date_utils.dart';

/// Turns a grid of text cells into daily menus without assuming one layout.
///
/// Every layout is first reduced to the same thing, a list of [_Slot]s
/// ("on this day label, for this meal, these items"). Only then are day labels
/// turned into calendar dates. Supported layouts:
///   * meals across the top, days down the side
///   * days or dates across the top, meals down the side
///   * one row per day and meal (Date | Meal | Items)
///   * free-form lists ("Monday", "Breakfast: Idli, Sambar", …)
class MenuTableParser {
  /// [now] is injectable so month and year inference can be tested.
  MenuTableParser({DateTime? now}) : _now = now ?? DateTime.now();

  final DateTime _now;

  /// Weeks filled by a weekday-only menu that names no month or date range.
  static const _openEndedWeeks = 4;

  /// Cells longer than this are notes or instructions, never a dish list.
  static const _maxItemCellLength = 300;

  /// Parses [grid]. [nameHint] (usually the file name) supplies the month and
  /// year when the sheet itself does not mention them.
  List<DailyMenu> parse(List<List<String>> grid, {String? nameHint}) {
    if (grid.isEmpty) return [];
    List<_Slot> best = const [];
    for (final read in [
      _readMealsAcross,
      _readDaysAcross,
      _readRowPerMeal,
      _readFreeForm,
    ]) {
      final slots = read(grid);
      if (_filled(slots) > _filled(best)) best = slots;
    }
    if (best.isEmpty) return [];
    return _build(best, _Calendar.infer(grid, nameHint, best, _now));
  }

  /// Number of distinct (day label, meal) pairs, used to compare layouts.
  int _filled(List<_Slot> slots) =>
      slots.map((s) => '${s.day.key}|${s.meal.index}').toSet().length;

  // ─── Layout: meals across the top ─────────────────────────────────────────

  List<_Slot> _readMealsAcross(List<List<String>> grid) {
    final slots = <_Slot>[];
    var columns = <int, _MealColumn>{};
    var dayCol = -1;
    DayLabel? day;
    var group = 0;
    var section = '';

    for (var r = 0; r < grid.length; r++) {
      final row = grid[r];
      if (_isBlank(row)) continue;

      final header = _mealHeader(row);
      if (header != null) {
        columns = header;
        dayCol = _findDayColumn(grid, r, columns.keys.toSet());
        day = null;
        continue;
      }

      section = _sectionOf(row) ?? section;
      if (dayCol < 0) {
        final banner = _bannerDay(row);
        if (banner != null) {
          day = banner;
          group++;
        }
      }
      if (columns.isEmpty) continue;

      // A "Veg | Non-Veg" row directly under the header labels the columns.
      if (day == null && _applySubHeader(row, columns)) continue;
      if (_endsTable(row)) {
        day = null;
        continue;
      }

      if (dayCol >= 0) {
        final cell = _at(row, dayCol);
        if (cell.isNotEmpty) {
          final label = DayLabel.tryParse(cell);
          if (label?.key != day?.key) group++;
          // Text that is not a day (a signature, a remark) ends the group.
          day = label;
        }
      }
      if (day == null) continue;

      final rowCategory = _rowCategory(row, columns.keys.toSet());
      columns.forEach((c, column) {
        _addSlot(slots, day!, column.meal, _at(row, c),
            group: group,
            category: column.category ?? rowCategory,
            section: section);
      });
    }
    return slots;
  }

  /// Maps column index to meal when [row] is a header naming meals.
  Map<int, _MealColumn>? _mealHeader(List<String> row) {
    final meals = <int, MealType>{};
    for (var c = 0; c < row.length; c++) {
      final meal = MealLabel.tryParse(row[c]);
      if (meal != null) meals[c] = meal;
    }
    final distinct = meals.values.toSet().length;
    final hasDayHeading = row.any(_isDayHeading);
    if (distinct < 2 && !(distinct == 1 && hasDayHeading)) return null;

    final result = <int, _MealColumn>{};
    MealType? current;
    for (var c = 0; c < row.length; c++) {
      if (meals.containsKey(c)) {
        current = meals[c];
        result[c] = _MealColumn(current!, Category.inHeading(row[c]));
      } else if (row[c].trim().isNotEmpty) {
        current = null; // Another heading, such as "Remarks".
      } else if (current != null) {
        // Blank heading: the previous heading spans this column too.
        result[c] = _MealColumn(current, null);
      }
    }
    return result;
  }

  bool _applySubHeader(List<String> row, Map<int, _MealColumn> columns) {
    final found = <int, String>{};
    for (var c = 0; c < row.length; c++) {
      if (row[c].trim().isEmpty) continue;
      final category = Category.exact(row[c]);
      if (category == null) return false;
      found[c] = category;
    }
    found.forEach((c, category) {
      final column = columns[c];
      if (column != null) columns[c] = _MealColumn(column.meal, category);
    });
    return true;
  }

  /// Picks the column under [headerRow] that holds the day labels, or -1.
  /// Real dates beat day numbers, which beat weekday names, so a table with
  /// both "Date" and "Day" columns uses the more precise one.
  int _findDayColumn(List<List<String>> grid, int headerRow, Set<int> skip) {
    var best = -1;
    var bestScore = 0;
    final width = grid.fold<int>(0, (w, row) => math.max(w, row.length));
    for (var c = 0; c < width; c++) {
      if (skip.contains(c)) continue;
      final heading = _at(grid[headerRow], c).toLowerCase();
      final isSerial = RegExp(r'^(s|sl|sr|serial)\b|^no\.?$|^#').hasMatch(heading);
      var score = 0;
      for (var r = headerRow + 1; r < grid.length; r++) {
        if (_mealHeader(grid[r]) != null) break;
        final label = DayLabel.tryParse(_at(grid[r], c));
        if (label == null) continue;
        if (label.dates.isNotEmpty) {
          score += 1000;
        } else if (label.days.isNotEmpty && label.weekdays.isNotEmpty) {
          score += 1000;
        } else if (label.days.isNotEmpty) {
          score += isSerial ? 1 : 100;
        } else {
          score += 10;
        }
      }
      if (score > bestScore) {
        bestScore = score;
        best = c;
      }
    }
    return best;
  }

  // ─── Layout: days across the top ──────────────────────────────────────────

  List<_Slot> _readDaysAcross(List<List<String>> grid) {
    final slots = <_Slot>[];
    var days = <int, DayLabel>{};
    MealType? meal;
    String? category;
    var group = 0;
    var section = '';

    for (final row in grid) {
      if (_isBlank(row)) continue;

      final header = _dayHeader(row);
      if (header != null) {
        // "Mon Tue …" above "1 2 …": combine the two heading rows.
        days = (meal == null && _sameColumns(days, header))
            ? {for (final e in header.entries) e.key: days[e.key]!.merge(e.value)}
            : header;
        group++;
        meal = null;
        continue;
      }
      section = _sectionOf(row) ?? section;
      if (days.isEmpty) continue;
      if (_endsTable(row)) {
        meal = null;
        continue;
      }

      final firstDay = days.keys.reduce(math.min);
      MealType? named;
      for (var c = 0; c < math.min(firstDay, row.length); c++) {
        named ??= MealLabel.tryParse(row[c]);
      }
      // A meal name on its own in the row is a banner across the table.
      final texts = row.where((c) => c.trim().isNotEmpty).toSet();
      final isBanner = texts.length == 1 && MealLabel.tryParse(texts.first) != null;
      if (isBanner) named = MealLabel.tryParse(texts.first);
      if (named != null) {
        meal = named;
        category = null;
      }
      if (meal == null || isBanner) continue;

      category = _rowCategory(row, days.keys.toSet()) ?? category;
      days.forEach((c, day) {
        _addSlot(slots, day, meal!, _at(row, c),
            group: group, category: category, section: section);
      });
    }
    return slots;
  }

  Map<int, DayLabel>? _dayHeader(List<String> row) {
    final labels = <int, DayLabel>{};
    var firstHeading = -1;
    for (var c = 0; c < row.length; c++) {
      final label = DayLabel.tryParse(row[c]);
      if (label != null) {
        if (firstHeading < 0) firstHeading = c;
        labels[c] = label;
      } else if (firstHeading >= 0 &&
          row[c].trim().isEmpty &&
          labels.containsKey(c - 1)) {
        labels[c] = labels[c - 1]!; // Heading spans several columns.
      }
    }
    final distinct = labels.values.map((l) => l.key).toSet().length;
    return distinct >= 2 ? labels : null;
  }

  bool _sameColumns(Map<int, DayLabel> a, Map<int, DayLabel> b) =>
      a.length == b.length && a.keys.every(b.containsKey);

  // ─── Layout: one row per day and meal ─────────────────────────────────────

  List<_Slot> _readRowPerMeal(List<List<String>> grid) {
    final width = grid.fold<int>(0, (w, row) => math.max(w, row.length));
    var mealCol = -1;
    var mealHits = 0;
    for (var c = 0; c < width; c++) {
      final hits = grid.where((r) => MealLabel.tryParse(_at(r, c)) != null);
      final distinct = hits.map((r) => MealLabel.tryParse(_at(r, c))).toSet();
      if (distinct.length >= 2 && hits.length > mealHits) {
        mealHits = hits.length;
        mealCol = c;
      }
    }
    if (mealCol < 0) return const [];
    final headerRow = math.max(
      0,
      grid.indexWhere((r) => MealLabel.tryParse(_at(r, mealCol)) != null) - 1,
    );
    final dayCol = _findDayColumn(grid, headerRow, {mealCol});

    final slots = <_Slot>[];
    final columnCategory = <int, String>{};
    DayLabel? day;
    MealType? meal;
    String? category;
    var group = 0;
    var section = '';
    for (final row in grid) {
      if (_isBlank(row)) continue;
      section = _sectionOf(row) ?? section;
      if (_endsTable(row)) {
        day = null;
        continue;
      }
      if (meal == null) {
        for (var c = 0; c < row.length; c++) {
          final found = Category.exact(row[c]);
          if (found != null) columnCategory[c] = found;
        }
      }
      final label = dayCol >= 0
          ? DayLabel.tryParse(_at(row, dayCol))
          : _bannerDay(row);
      if (label != null) {
        if (label.key != day?.key) {
          meal = null;
          group++;
        }
        day = label;
      }
      final named = MealLabel.tryParse(_at(row, mealCol));
      if (named != null) {
        meal = named;
        category = null;
      }
      if (day == null || meal == null) continue;

      final first = math.max(mealCol, dayCol) + 1;
      category = _rowCategory(row, const {}) ?? category;
      for (var c = first; c < row.length; c++) {
        if (Category.exact(row[c]) != null) continue;
        _addSlot(slots, day, meal, row[c],
            group: group,
            category: columnCategory[c] ?? category,
            section: section);
      }
    }
    return slots;
  }

  // ─── Layout: free-form list ───────────────────────────────────────────────

  List<_Slot> _readFreeForm(List<List<String>> grid) {
    final slots = <_Slot>[];
    DayLabel? day;
    MealType? meal;
    String? category;
    var group = 0;
    final lines = grid
        .expand((row) => row)
        .expand((cell) => cell.split('\n'))
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty);

    for (final line in lines) {
      final label =
          DayLabel.tryParse(line.replaceFirst(RegExp(r'\s*[:\-–]+$'), '')) ??
              (line.length < 60 ? DayLabel.fullDateIn(line) : null);
      if (label != null) {
        day = label;
        group++;
        meal = null;
        category = null;
        continue;
      }
      if (isNoteHeading(line)) {
        day = null;
        continue;
      }
      final named = MealLabel.tryParse(line);
      if (named != null) {
        meal = named;
        category = null;
        continue;
      }
      var text = line;
      final prefix = RegExp(r'^([^:–\-]{2,30})\s*[:–\-]\s*(.+)$').firstMatch(line);
      final inline = prefix == null ? null : MealLabel.tryParse(prefix.group(1)!);
      if (inline != null) {
        meal = inline;
        category = null;
        text = prefix!.group(2)!;
      }
      final heading = Category.exact(text);
      if (heading != null) {
        category = heading;
        continue;
      }
      if (day == null || meal == null) continue;
      _addSlot(slots, day, meal, text, group: group, category: category);
    }
    return slots;
  }

  // ─── Shared row helpers ───────────────────────────────────────────────────

  static String _at(List<String> row, int c) =>
      c >= 0 && c < row.length ? row[c].trim() : '';

  static bool _isBlank(List<String> row) => row.every((c) => c.trim().isEmpty);

  static bool _isDayHeading(String cell) =>
      RegExp(r'^(day|date|days|dates|dated|weekday)\b', caseSensitive: false)
          .hasMatch(cell.trim());

  static final _noteHeading = RegExp(
    r'^\W*(note|notes|n\.b|instructions?|important|terms|rules|remarks?|'
    r'(mess|general|service|mess service|special)\s+(service\s+)?instructions?)\b',
    caseSensitive: false,
  );

  /// Whether [text] introduces notes, such as "MESS SERVICE INSTRUCTIONS".
  static bool isNoteHeading(String text) => _noteHeading.hasMatch(text);

  /// Whether [row] starts the notes that follow a menu table.
  static bool _endsTable(List<String> row) {
    final texts = row.where((c) => c.trim().isNotEmpty).toSet();
    return texts.length == 1 && isNoteHeading(texts.first);
  }

  /// A single-cell row such as "NON-VEG MENU" separates stacked tables.
  static String? _sectionOf(List<String> row) {
    final texts = row.where((c) => c.trim().isNotEmpty).toSet();
    if (texts.length != 1 || texts.first.length > 80) return null;
    return Category.inHeading(texts.first);
  }

  static DayLabel? _bannerDay(List<String> row) {
    final texts = row.where((c) => c.trim().isNotEmpty).toSet();
    if (texts.length != 1 || texts.first.length > 80) return null;
    return DayLabel.tryParse(texts.first) ?? DayLabel.fullDateIn(texts.first);
  }

  /// Category named in a side column, e.g. "Veg" next to the day.
  static String? _rowCategory(List<String> row, Set<int> itemColumns) {
    for (var c = 0; c < row.length; c++) {
      if (itemColumns.contains(c)) continue;
      final category = Category.exact(row[c]);
      if (category != null) return category;
    }
    return null;
  }

  void _addSlot(
    List<_Slot> slots,
    DayLabel day,
    MealType meal,
    String text, {
    required int group,
    String? category,
    String section = '',
  }) {
    if (text.trim().isEmpty || text.length > _maxItemCellLength) return;
    final items = MenuItemText.split(text, category: category);
    if (items.isEmpty) return;
    slots.add(_Slot(day, meal, items, section, group));
  }

  // ─── Slots to dated menus ─────────────────────────────────────────────────

  List<DailyMenu> _build(List<_Slot> slots, _Calendar calendar) {
    // A weekday listed twice for the same meal is a rotating menu: the first
    // "Monday" is week 1, the second is week 2, and so on.
    final rotation = <String, List<int>>{};
    for (final slot in slots) {
      final seen = rotation.putIfAbsent(slot.rotationKey, () => []);
      if (!seen.contains(slot.group)) seen.add(slot.group);
    }

    final days = <String, MenuDayBuilder>{};
    for (final slot in slots) {
      final seen = rotation[slot.rotationKey]!;
      final dates = calendar.resolve(slot.day,
          turn: seen.indexOf(slot.group), turns: seen.length);
      final numbers = dates.map((d) => d.day).toSet();
      for (final date in dates) {
        final iso = MealDateUtils.toIso(date);
        final builder = days.putIfAbsent(iso, () => MenuDayBuilder(iso));
        for (final item in slot.items) {
          final scoped = item.forDay(date.day, numbers);
          if (scoped != null) {
            builder.addItem(slot.meal, scoped, category: item.category);
          }
        }
      }
    }
    return days.values
        .map((b) => b.build())
        .where((m) => m.meals.isNotEmpty)
        .toList()
      ..sort((a, b) => a.date.compareTo(b.date));
  }
}

class _Slot {
  _Slot(this.day, this.meal, this.items, this.section, this.group);
  final DayLabel day;
  final MealType meal;
  final List<MenuItemText> items;
  final String section;

  /// Which block of the table this came from; a new block starts whenever the
  /// day label changes, or at each heading row when days run across.
  final int group;

  String get rotationKey => '$section|${day.key}|${meal.index}';
}

class _MealColumn {
  const _MealColumn(this.meal, this.category);
  final MealType meal;
  final String? category;
}

// ─── Meal labels ────────────────────────────────────────────────────────────

/// Recognises cells that name a meal, by word ("Lunch (Veg)") or by serving
/// time ("12:30 - 2:00 PM"). Dishes such as "Tea/Coffee" are not labels.
abstract final class MealLabel {
  static const _words = {
    MealType.breakfast: r'break[\s\-]?fast|morning|tiffin|b\s?/\s?f|bf',
    MealType.lunch: r'lunch|afternoon|mid[\s\-]?day|ln',
    MealType.snacks:
        r'(?:evening\s+)?snacks?|evening\s+tea|evening|hi(?:gh)?[\s\-]?tea|tea\s?time|tea|eve|sn',
    MealType.dinner: r'dinner|supper|night|dn',
  };

  static final _patterns = {
    for (final e in _words.entries) e.key: RegExp('^(?:${e.value})(?![a-z])'),
  };

  /// Words that may surround a meal name without making it a dish.
  static final _qualifiers = RegExp(
    r'\b(?:non|veg|nv|vegetarian|special|spl|regular|menu|items?|meal|time|'
    r'timings?|snacks?|tea|am|pm|a\.m|p\.m|to|from|and|hrs?|noon|breakfast|lunch|dinner)\b',
  );

  static final _time = RegExp(
    r'(\d{1,2})(?:[:.](\d{2}))?\s*([ap])?\.?\s*(?:m\.?)?\s*(?:-|–|to)\s*'
    r'(\d{1,2})(?:[:.](\d{2}))?\s*([ap])?\.?\s*(?:m\b\.?)?',
  );

  static MealType? tryParse(String cell) {
    final text = cell
        .toLowerCase()
        .replaceAll(RegExp(r'\s+'), ' ')
        // Scans often add a stray mark in front of a word.
        .replaceFirst(RegExp(r'^[^a-z0-9]+'), '')
        .trim();
    if (text.isEmpty || text.length > 60) return null;
    for (final entry in _patterns.entries) {
      final match = entry.value.firstMatch(text);
      if (match == null) continue;
      final word = match.group(0)!;
      final rest = text
          .substring(match.end)
          .replaceAll(_qualifiers, '')
          .replaceAll(RegExp(r'[^a-z]'), '');
      if (rest.isNotEmpty) return null;
      if (word == 'tea' && text != 'tea') return null;
      return entry.key;
    }
    return _fromTime(text);
  }

  static MealType? _fromTime(String text) {
    final match = _time.matchAsPrefix(text);
    if (match == null || match.end != text.length) return null;
    final hasMinutes = match.group(2) != null || match.group(5) != null;
    final suffix = match.group(3) ?? match.group(6);
    if (!hasMinutes && suffix == null) return null; // "1-7" is a day range.
    var start = int.parse(match.group(1)!);
    final end = int.parse(match.group(4)!);
    if (start > 23 || end > 24) return null;
    // "11:30 - 2:00 PM" starts in the morning although the suffix says PM.
    final startsPm = match.group(3) == 'p' ||
        (match.group(3) == null && suffix == 'p' && start <= end);
    if (startsPm && start < 12) start += 12;
    if (start < 5) start += 12;
    if (start < 11) return MealType.breakfast;
    if (start < 15) return MealType.lunch;
    if (start < 19) return MealType.snacks;
    return MealType.dinner;
  }
}

// ─── Categories ─────────────────────────────────────────────────────────────

/// Veg, Non-Veg and Special detection.
abstract final class Category {
  static const veg = 'Veg';
  static const nonVeg = 'Non-Veg';
  static const special = 'Special';

  static final _nonVegWord =
      RegExp(r'\b(?:non[\s\-]*veg(?:etarian)?|nv)\b', caseSensitive: false);
  static final _vegWord =
      RegExp(r'\b(?:veg|vegetarian)\b', caseSensitive: false);
  static final _specialWord =
      RegExp(r'\b(?:special|spl)\b', caseSensitive: false);
  static final _meat = RegExp(
    r'\b(?:eggs?(?!\s*-?\s*(?:less|free|plant))|chicken|fish|mutton|'
    r'oml?e?let+e?s?|meat(?!\s*maker)|prawns?|shrimps?|keema|kheema|beef|pork|lamb)',
    caseSensitive: false,
  );

  /// The category when [cell] is nothing but a category name.
  static String? exact(String cell) {
    final text = cell.trim();
    if (text.isEmpty || text.length > 30) return null;
    final rest = text
        .replaceAll(_nonVegWord, '')
        .replaceAll(_vegWord, '')
        .replaceAll(_specialWord, '')
        .replaceAll(RegExp(r'\b(?:regular|menu|items?)\b', caseSensitive: false), '')
        .replaceAll(RegExp(r'[^A-Za-z0-9]'), '');
    return rest.isEmpty ? inHeading(text) : null;
  }

  /// The category named inside a heading, or null when it names none or
  /// covers both ("Veg & Non-Veg").
  static String? inHeading(String heading) {
    final withoutNonVeg = heading.replaceAll(_nonVegWord, ' ');
    final hasNonVeg = withoutNonVeg != heading;
    final hasVeg = _vegWord.hasMatch(withoutNonVeg);
    if (hasNonVeg && hasVeg) return null;
    if (hasNonVeg) return nonVeg;
    if (_specialWord.hasMatch(heading)) return special;
    return hasVeg ? veg : null;
  }

  static bool isNonVeg(String dish) {
    if (_nonVegWord.hasMatch(dish)) return true;
    return _meat.hasMatch(dish);
  }
}

// ─── Dishes ─────────────────────────────────────────────────────────────────

/// One dish, possibly limited to some of the dates sharing its cell.
class MenuItemText {
  MenuItemText(this.name, {this.category});
  final String name;
  final String? category;

  static final _dayNote = RegExp(r'\s*\(\s*(\d{1,2}(?:\s*(?:,|&|and)\s*\d{1,2})*)\s*\)');

  /// Splits a cell into dishes. Separators inside brackets are kept, so
  /// "Masala Dosa (1, 29)" stays one dish.
  static List<MenuItemText> split(String text, {String? category}) {
    final items = <MenuItemText>[];
    final prefix = RegExp(
      r'^\s*(non[\s\-]*veg(?:etarian)?|veg(?:etarian)?|special)\s*:\s*',
      caseSensitive: false,
    );
    for (final line in text.split('\n')) {
      final match = prefix.firstMatch(line);
      final lineCategory =
          match == null ? category : Category.inHeading(match.group(1)!);
      for (final part in _splitOutsideBrackets(line.substring(match?.end ?? 0))) {
        final name = part
            .trim()
            .replaceFirst(RegExp(r'^(?:[-•·*➢►]+|\d{1,2}[.)](?!\d))\s*'), '')
            .replaceAll(RegExp(r'\s+'), ' ')
            .trim();
        if (_isDish(name)) items.add(MenuItemText(name, category: lineCategory));
      }
    }
    return items;
  }

  static List<String> _splitOutsideBrackets(String text) {
    final parts = <String>[];
    // An unclosed bracket must not swallow the rest of the cell.
    final balanced =
        '('.allMatches(text).length == ')'.allMatches(text).length;
    var depth = 0;
    var start = 0;
    for (var i = 0; i < text.length; i++) {
      final char = text[i];
      if (balanced && char == '(') depth++;
      if (balanced && char == ')') depth = math.max(0, depth - 1);
      final isWithout = char == '/' &&
          i > 0 &&
          text[i - 1].toLowerCase() == 'w' &&
          (i == 1 || text[i - 2] == ' ');
      if (depth == 0 && ',;/|'.contains(char) && !isWithout) {
        parts.add(text.substring(start, i));
        start = i + 1;
      }
    }
    return parts..add(text.substring(start));
  }

  static bool _isDish(String name) {
    if (name.length < 2 || !RegExp(r'\p{L}', unicode: true).hasMatch(name)) {
      return false;
    }
    if (RegExp(r'^(?:nil|none|n\.?a\.?|holiday|closed)$', caseSensitive: false)
        .hasMatch(name)) {
      return false;
    }
    // A serving time such as "7:30 AM to 9:00 AM".
    return !RegExp(r'^[\d:.\s\-–]*\d(?:[\d:.\s\-–]|am|pm|to|hrs)*$',
            caseSensitive: false)
        .hasMatch(name);
  }

  /// The dish name for day-of-month [day], or null when a note such as
  /// "(1, 29)" reserves it for other dates in the same group.
  String? forDay(int day, Set<int> groupDays) {
    if (groupDays.length < 2) return name;
    final note = _dayNote.firstMatch(name);
    if (note == null) return name;
    final only = RegExp(r'\d+')
        .allMatches(note.group(1)!)
        .map((m) => int.parse(m.group(0)!))
        .toSet();
    if (!groupDays.containsAll(only)) return name; // A quantity, not dates.
    if (!only.contains(day)) return null;
    return name.replaceRange(note.start, note.end, '').trim();
  }
}

// ─── Day labels ─────────────────────────────────────────────────────────────

/// What a day cell says: exact dates, day-of-month numbers, weekdays, or a
/// week of the month. "Tue\n1, 15, 29" has weekday 2 and days 1, 15, 29.
class DayLabel {
  DayLabel._({
    this.dates = const [],
    this.days = const [],
    this.weekdays = const {},
    this.weeks = const {},
  });

  /// Dates with a month; the year is 0 when the label gives none.
  final List<({int year, int month, int day})> dates;
  final List<int> days;
  final Set<int> weekdays;
  final Set<int> weeks;

  late final String key = '$dates|$days|${weekdays.toList()..sort()}|$weeks';

  DayLabel merge(DayLabel other) => DayLabel._(
        dates: dates.isNotEmpty ? dates : other.dates,
        days: days.isNotEmpty ? days : other.days,
        weekdays: {...weekdays, ...other.weekdays},
        weeks: {...weeks, ...other.weeks},
      );

  static const _month =
      r'(jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|june?|july?|'
      r'aug(?:ust)?|sept?(?:ember)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)';
  static final _iso = RegExp(r'\b(\d{4})-(\d{1,2})-(\d{1,2})(?:[t ][\d:.]+z?)?');
  static final _numeric = RegExp(r'\b(\d{1,2})[/.\-](\d{1,2})[/.\-](\d{4}|\d{2})\b');
  static final _dayFirst =
      RegExp('\\b(\\d{1,2})[\\s\\-/.,]*$_month\\b\\.?(?:[\\s\\-/.,\']*(\\d{4}|\\d{2})\\b)?');
  static final _monthFirst =
      RegExp('\\b$_month\\.?[\\s\\-/.]*(\\d{1,2})\\b(?:[\\s\\-/.,]+(\\d{4})\\b)?');
  static final _weekday = RegExp(
    r'\b(mon|tue|wed|thu|fri|sat|sun)(?:day|s|sday|nesday|r|rs|rsday|urday)?\b',
  );
  static const _weekdayNames = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];

  static int monthNumber(String name) =>
      const {
        'jan': 1, 'feb': 2, 'mar': 3, 'apr': 4, 'may': 5, 'jun': 6, //
        'jul': 7, 'aug': 8, 'sep': 9, 'oct': 10, 'nov': 11, 'dec': 12,
      }[name.toLowerCase().substring(0, 3)] ??
      0;

  static bool _valid(int year, int month, int day) {
    if (month < 1 || month > 12 || day < 1 || day > 31) return false;
    if (year == 0) return true;
    return year >= 2000 && year <= 2100 && DateTime(year, month, day).month == month;
  }

  /// Parses [cell] when it is only a day label; dishes return null.
  static DayLabel? tryParse(String cell) {
    var text = cell
        .toLowerCase()
        .replaceAll(RegExp(r'[–—]'), '-')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (text.isEmpty || text.length > 80) return null;
    text = text.replaceAllMapped(
        RegExp(r'\b(\d{1,2})(?:st|nd|rd|th)\b'), (m) => m.group(1)!);

    final dates = <({int year, int month, int day})>[];
    String take(RegExp pattern, ({int year, int month, int day})? Function(Match) read) =>
        text.replaceAllMapped(pattern, (m) {
          final date = read(m);
          if (date == null || !_valid(date.year, date.month, date.day)) {
            return m.group(0)!;
          }
          dates.add(date);
          return ' @ ';
        });
    int year(String? s) {
      final y = int.tryParse(s ?? '') ?? 0;
      return y > 0 && y < 100 ? 2000 + y : y;
    }

    text = take(_iso, (m) => (year: year(m[1]), month: int.parse(m[2]!), day: int.parse(m[3]!)));
    text = take(_numeric, (m) {
      final a = int.parse(m[1]!), b = int.parse(m[2]!), y = year(m[3]);
      if (b <= 12) return (year: y, month: b, day: a);
      // Month first is accepted only with a full year: "1/15/29" is a day list.
      return m[3]!.length == 4 ? (year: y, month: a, day: b) : null;
    });
    text = take(_dayFirst, (m) => (year: year(m[3]), month: monthNumber(m[2]!), day: int.parse(m[1]!)));
    text = take(_monthFirst, (m) => (year: year(m[3]), month: monthNumber(m[1]!), day: int.parse(m[2]!)));

    if (dates.length == 2 && RegExp(r'@\s*(?:-|to)\s*@').hasMatch(text)) {
      _expandRange(dates);
    }

    final weeks = <int>{};
    text = text.replaceAllMapped(
        RegExp(r'\bweeks?\s*-?\s*(\d(?:\s*(?:,|&|and|/)\s*\d)*)'), (m) {
      weeks.addAll(RegExp(r'\d').allMatches(m[1]!).map((d) => int.parse(d[0]!)));
      return ' ';
    });

    final found = _weekday.allMatches(text).toList();
    final weekdays = {
      for (final m in found) _weekdayNames.indexOf(m.group(1)!) + 1,
    };
    if (found.length == 2 &&
        RegExp(r'^\s*(?:-|to)\s*$')
            .hasMatch(text.substring(found[0].end, found[1].start))) {
      final from = weekdays.first, to = weekdays.last;
      for (var d = from; d != to; d = d % 7 + 1) {
        weekdays.add(d);
      }
    }
    text = text.replaceAll(_weekday, ' ');

    // Whatever words remain must be fillers, or this is a dish or a title.
    final leftover = text
        .replaceAll(RegExp(r'\b(?:day|date|and|to)\b'), '')
        .replaceAll(RegExp(r'[^a-z]'), '');
    if (leftover.isNotEmpty) return null;
    if (RegExp(r'[:%+₹]|\d\.\d').hasMatch(text.replaceAll(RegExp(r':\s*$'), ''))) {
      return null;
    }

    final days = <int>[];
    if (dates.isEmpty) {
      final serial = RegExp(r'^\s*(\d{5})\s*$').firstMatch(text);
      if (serial != null) {
        // A date stored as a plain spreadsheet number.
        final date = DateTime(1899, 12, 30 + int.parse(serial[1]!));
        if (date.year < 2000 || date.year > 2100) return null;
        dates.add((year: date.year, month: date.month, day: date.day));
      } else {
        final range =
            RegExp(r'^\D*(\d{1,2})\s*(?:-|to)\s*(\d{1,2})\D*$').firstMatch(text);
        if (range != null && int.parse(range[1]!) < int.parse(range[2]!)) {
          for (var d = int.parse(range[1]!); d <= int.parse(range[2]!); d++) {
            days.add(d);
          }
        } else {
          days.addAll(RegExp(r'\d+').allMatches(text).map((m) => int.parse(m[0]!)));
        }
        if (days.any((d) => d < 1 || d > 31)) return null;
      }
    }
    if (dates.isEmpty && days.isEmpty && weekdays.isEmpty) return null;
    return DayLabel._(dates: dates, days: days, weekdays: weekdays, weeks: weeks);
  }

  static void _expandRange(List<({int year, int month, int day})> dates) {
    final a = dates[0], b = dates[1];
    final yearB = b.year == 0 ? a.year : b.year;
    final yearA = a.year == 0 ? yearB : a.year;
    // Any leap year works for counting when neither end has one.
    final from = DateTime(yearA == 0 ? 2000 : yearA, a.month, a.day);
    final to = DateTime(yearB == 0 ? 2000 : yearB, b.month, b.day);
    final length = (to.difference(from).inHours / 24).round();
    if (length < 0 || length > 62) return;
    dates.clear();
    for (var i = 0; i <= length; i++) {
      final d = DateTime(from.year, from.month, from.day + i);
      dates.add((year: yearA == 0 ? 0 : d.year, month: d.month, day: d.day));
    }
  }

  /// Finds a complete date inside a title such as "Menu for 5 January 2027".
  static DayLabel? fullDateIn(String text) {
    final lower = text.toLowerCase();
    for (final pattern in [_iso, _numeric, _dayFirst, _monthFirst]) {
      final match = pattern.firstMatch(lower);
      if (match == null) continue;
      final label = tryParse(match.group(0)!);
      if (label != null && label.dates.length == 1 && label.dates.first.year != 0) {
        return label;
      }
    }
    return null;
  }
}

// ─── Calendar ───────────────────────────────────────────────────────────────

/// Decides which month, year or date range a menu covers.
class _Calendar {
  _Calendar(this.year, this.month, {required this.isExplicit, this.from, this.to, required this.now});

  final int year;
  final int month;

  /// Whether the menu itself identified the month.
  final bool isExplicit;
  final DateTime? from;
  final DateTime? to;
  final DateTime now;

  static final _monthYear = RegExp(
    "\\b${DayLabel._month}\\b[\\s\\-,.'/]*(\\d{4})\\b",
    caseSensitive: false,
  );

  /// A month without a year. "May" is also a verb, so it needs context.
  static final _monthOnly = RegExp(
    r'\b(january|february|march|april|june|july|august|september|october|november|december)\b'
    r'|\b(?:month of|for|menu)\W+(may)\b|\b(may)\W+(?:month|menu)\b',
    caseSensitive: false,
  );

  static _Calendar infer(
    List<List<String>> grid,
    String? nameHint,
    List<_Slot> slots,
    DateTime now,
  ) {
    final cells = [
      for (final row in grid)
        for (final cell in row)
          if (cell.trim().isNotEmpty && cell.length <= 120) cell,
    ];
    final hint = (nameHint ?? '').replaceAll(RegExp(r'[_.]+'), ' ');

    // A title such as "4 Jan 2027 to 10 Jan 2027" limits a weekly menu.
    for (final cell in cells) {
      final range = _rangeIn(cell);
      if (range != null) {
        return _Calendar(range.$1.year, range.$1.month,
            isExplicit: true, from: range.$1, to: range.$2, now: now);
      }
    }

    for (final text in [...cells, hint]) {
      final match = _monthYear.firstMatch(text);
      if (match != null) {
        return _Calendar(int.parse(match[2]!), DayLabel.monthNumber(match[1]!),
            isExplicit: true, now: now);
      }
    }

    int? month;
    for (final text in [...cells, hint]) {
      final match = _monthOnly.firstMatch(text);
      if (match != null) {
        month = DayLabel.monthNumber((match[1] ?? match[2] ?? match[3])!);
        break;
      }
    }

    // Without a year, use the nearest month in which weekdays and day numbers
    // agree: "Tue 1, 15, 29" fits December 2026 but not December 2025.
    var best = DateTime(now.year, now.month);
    var bestScore = double.negativeInfinity;
    for (var offset = -11; offset <= 11; offset++) {
      final candidate = DateTime(now.year, now.month + offset);
      if (month != null && candidate.month != month) continue;
      if (month == null && (offset < -1 || offset > 2)) continue;
      var agree = 0;
      for (final day in {for (final s in slots) s.day.key: s.day}.values) {
        if (day.weekdays.length != 1) continue;
        for (final d in day.days) {
          final date = DateTime(candidate.year, candidate.month, d);
          if (date.month != candidate.month) continue;
          agree += date.weekday == day.weekdays.first ? 1 : -1;
        }
      }
      // Ties go to the nearest month, then to the upcoming one.
      final score = agree * 100.0 - offset.abs() - (offset < 0 ? 0.5 : 0);
      if (score > bestScore) {
        bestScore = score;
        best = candidate;
      }
    }
    return _Calendar(best.year, best.month, isExplicit: month != null, now: now);
  }

  static (DateTime, DateTime)? _rangeIn(String cell) {
    final parts = cell.toLowerCase().split(RegExp(r'\s+(?:to|till|until|-|–)\s+'));
    if (parts.length != 2) return null;
    final end = DayLabel.fullDateIn(parts[1]);
    if (end == null) return null;
    final to = end.dates.first;
    var start = DayLabel.fullDateIn(parts[0])?.dates.first;
    if (start == null) {
      final match = DayLabel._dayFirst.firstMatch(parts[0]);
      if (match == null) return null;
      start = (
        year: to.year,
        month: DayLabel.monthNumber(match[2]!),
        day: int.parse(match[1]!),
      );
    }
    final a = DateTime(start.year, start.month, start.day);
    final b = DateTime(to.year, to.month, to.day);
    return b.isBefore(a) ? null : (a, b);
  }

  /// Dates for [label]. For rotating weekday menus, [turn] of [turns] picks
  /// the matching weeks.
  List<DateTime> resolve(DayLabel label, {int turn = 0, int turns = 1}) {
    if (label.dates.isNotEmpty) {
      return [
        for (final d in label.dates)
          DateTime(d.year != 0 ? d.year : _yearFor(d.month), d.month, d.day),
      ];
    }
    if (label.days.isNotEmpty) {
      return [
        for (final d in label.days)
          if (DateTime(year, month, d).month == month) DateTime(year, month, d),
      ];
    }

    final DateTime start, end;
    if (from != null) {
      (start, end) = (from!, to!);
    } else if (isExplicit) {
      (start, end) = (DateTime(year, month), DateTime(year, month + 1, 0));
    } else {
      start = DateTime(now.year, now.month, now.day - (now.weekday - 1));
      end = DateTime(start.year, start.month,
          start.day + 7 * MenuTableParser._openEndedWeeks - 1);
    }
    final result = <DateTime>[];
    for (var i = 0;; i++) {
      final date = DateTime(start.year, start.month, start.day + i);
      if (date.isAfter(end)) break;
      if (!label.weekdays.contains(date.weekday)) continue;
      final week = i ~/ 7;
      final matches = label.weeks.isNotEmpty
          ? label.weeks.contains(week + 1)
          : week % turns == turn;
      if (matches) result.add(date);
    }
    return result;
  }

  /// The year that puts [m] closest to the menu's own month.
  int _yearFor(int m) {
    final distance = m - month;
    if (distance > 6) return year - 1;
    if (distance < -6) return year + 1;
    return year;
  }
}

// ─── Day builder ────────────────────────────────────────────────────────────

/// Collects the dishes of one date and builds its [DailyMenu].
class MenuDayBuilder {
  MenuDayBuilder(this.date);

  final String date;
  final Map<MealType, List<({String name, String category})>> _items = {};

  void addItem(MealType type, String name, {String? category}) {
    final clean = _titleCase(name.trim());
    if (clean.isEmpty) return;
    final list = _items.putIfAbsent(type, () => []);
    if (list.any((e) => e.name.toLowerCase() == clean.toLowerCase())) return;
    final resolved = category == Category.special
        ? Category.special
        : category == Category.nonVeg || Category.isNonVeg(clean)
            ? Category.nonVeg
            : Category.veg;
    list.add((name: clean, category: resolved));
  }

  DailyMenu build() => DailyMenu(
        date: date,
        meals: [
          for (final type in MealType.values)
            if (_items[type]?.isNotEmpty ?? false)
              Meal(
                id: '${date}_${type.name}',
                type: type,
                date: date,
                hour: type.defaultHour,
                minute: type.defaultMinute,
                items: [
                  for (final (i, item) in _items[type]!.indexed)
                    FoodItem(
                      id: '${date}_${type.name}_$i',
                      name: item.name,
                      isVegetarian: !(item.category == Category.nonVeg ||
                          Category.isNonVeg(item.name)),
                      category: item.category,
                    ),
                ],
                isReminderEnabled: true,
              ),
        ],
      );

  static String _titleCase(String text) => text
      .toLowerCase()
      .replaceAllMapped(
        RegExp(r'(^|[\s(+&]|non-)([a-z])'),
        (m) => '${m[1]}${m[2]!.toUpperCase()}',
      )
      .replaceAll(RegExp(r'\bNv\b'), 'NV');
}
