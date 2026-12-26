import 'dart:math' as math;
import 'dart:ui';

import 'menu_table_parser.dart';

/// One line of text and where it sits on its page.
class OcrLine {
  const OcrLine(this.text, this.box, this.page);
  final String text;
  final Rect box;
  final int page;
}

/// Rebuilds the table of a scanned or PDF menu from the positions of its text
/// lines, giving the same kind of grid a spreadsheet does. [MenuTableParser]
/// then reads both the same way.
class OcrTableBuilder {
  /// Horizontal borders between columns, left to right.
  List<double> _borders = const [];

  /// How many leading columns hold day or meal labels rather than dishes.
  int _labelColumns = 0;

  /// Typical height of a text line, the unit for every distance below.
  double _height = 0;

  List<List<String>> build(List<OcrLine> source) {
    final lines = _stackPages(
        source.where((line) => line.text.trim().isNotEmpty).toList());
    if (lines.isEmpty) return [];
    final heights = lines.map((l) => l.box.height).toList()..sort();
    _height = heights[heights.length ~/ 2];

    final rows = _dropRepeatedHeaders(_groupRows(lines));
    final grid = <List<String>>[];
    var r = 0;
    while (r < rows.length && !_isHeader(rows[r])) {
      grid.add([for (final line in rows[r++]) line.text.trim()]);
    }
    while (r < rows.length) {
      // Two heading rows in a row (weekday above date) are one heading.
      final headers = [rows[r++]];
      while (r < rows.length && _isHeader(rows[r])) {
        headers.add(rows[r++]);
      }
      final body = <List<OcrLine>>[];
      while (r < rows.length && !_isHeader(rows[r]) && !_isBreak(rows[r])) {
        body.add(rows[r++]);
      }
      _findColumns(headers.first, [...headers, ...body]);
      grid.addAll(headers.map(_toCells));
      grid.addAll(_readBody(headers.last, body.expand((row) => row).toList()));
      // Notes and titles between tables are kept as plain rows.
      while (r < rows.length && !_isHeader(rows[r])) {
        grid.add([for (final line in rows[r++]) line.text.trim()]);
      }
    }
    return grid;
  }

  /// Places pages under each other without their margins, because a table (and
  /// even one day of it) often continues on the next page.
  List<OcrLine> _stackPages(List<OcrLine> lines) {
    final pages = lines.map((l) => l.page).toSet().toList()..sort();
    final result = <OcrLine>[];
    var bottom = 0.0;
    var previous = <String>{};
    for (final page in pages) {
      final own = lines.where((l) => l.page == page).toList()
        ..sort((a, b) => a.box.top.compareTo(b.box.top));
      // PDF exports repeat the label of a day cut by the page break above the
      // next page's table, hidden under the margin.
      while (own.length > 1 &&
          own[0].box.bottom < own[1].box.bottom - own[0].box.height * 0.3 &&
          previous.contains(own[0].text.trim()) &&
          DayLabel.tryParse(own[0].text) != null) {
        own.removeAt(0);
      }
      previous = own.map((l) => l.text.trim()).toSet();
      final top = own.map((l) => l.box.top).reduce(math.min);
      final height = own.first.box.height;
      for (final l in own) {
        result.add(OcrLine(
            l.text, l.box.translate(0, bottom - top + height * 0.4), 0));
      }
      bottom = result.map((l) => l.box.bottom).reduce(math.max);
    }
    return result;
  }

  List<List<OcrLine>> _groupRows(List<OcrLine> lines) {
    final sorted = [...lines]
      ..sort((a, b) => a.box.center.dy.compareTo(b.box.center.dy));
    final rows = <List<OcrLine>>[];
    var y = double.negativeInfinity;
    for (final line in sorted) {
      if (line.box.center.dy - y > _height * 0.6) {
        rows.add([]);
        y = line.box.center.dy;
      }
      rows.last.add(line);
    }
    for (final row in rows) {
      row.sort((a, b) => a.box.left.compareTo(b.box.left));
    }
    return rows;
  }

  /// Whether [row] ends a table: notes, or the title of another menu.
  bool _isBreak(List<OcrLine> row) {
    if (row.length != 1) return false;
    final text = row.single.text;
    return MenuTableParser.isNoteHeading(text) || _isTitle(text);
  }

  bool _isTitle(String text) =>
      RegExp(r'\bmenu\b', caseSensitive: false).hasMatch(text) &&
      MealLabel.tryParse(text) == null;

  /// A heading printed again on each page would cut a day in two.
  List<List<OcrLine>> _dropRepeatedHeaders(List<List<OcrLine>> rows) {
    String? last;
    return rows.where((row) {
      if (!_isHeader(row)) {
        // A new title, such as "SPECIAL MENU", starts a separate table.
        if (row.length == 1 && _isTitle(row.single.text)) last = null;
        return true;
      }
      final text = row.map((l) => l.text.trim().toLowerCase()).join('|');
      final repeated = text == last;
      last = text;
      return !repeated;
    }).toList();
  }

  bool _isHeader(List<OcrLine> row) {
    if (row.length < 2) return false;
    final meals = row.map((l) => MealLabel.tryParse(l.text)).nonNulls.toSet();
    if (meals.length >= 2) return true;
    final days = row.map((l) => DayLabel.tryParse(l.text)).nonNulls.toList();
    final distinct = days.map((d) => d.key).toSet().length;
    final named = days.where((d) => d.weekdays.isNotEmpty || d.dates.isNotEmpty);
    // Bare numbers alone could be quantities, so ask for a longer run, and
    // "Date | Day" cells beside dishes are two labels but not a heading.
    if (days.length == 2 && row.length > 3) return false;
    return distinct >= (named.length >= 2 ? 2 : 4);
  }

  void _findColumns(List<OcrLine> header, List<List<OcrLine>> rows) {
    final lines = rows.expand((row) => row).toList();
    final centers = [for (final l in header) l.box.center.dx];
    _labelColumns = header.indexWhere((l) =>
        MealLabel.tryParse(l.text) != null || DayLabel.tryParse(l.text) != null);

    if (_labelColumns == 0) {
      // The label column has no heading of its own.
      final left = lines.map((l) => l.box.left).reduce(math.min);
      final border = _emptiest(lines, left + _height, centers.first);
      if (rows.skip(1).expand((r) => r).any((l) => l.box.right <= border)) {
        centers.insert(0, left);
        _labelColumns = 1;
      }
    }
    _borders = [
      for (var i = 0; i + 1 < centers.length; i++)
        _emptiest(lines, centers[i], centers[i + 1]),
    ];
  }

  /// The middle of the widest vertical strip between [from] and [to] that the
  /// fewest lines cross, i.e. the gap between two columns.
  double _emptiest(List<OcrLine> lines, double from, double to) {
    if (to <= from) return from;
    final step = (to - from) / 200;
    var fewest = lines.length + 1;
    var widest = 0.0;
    var best = (from + to) / 2;
    var start = from;
    int? count;
    void close(double x) {
      if (count == null) return;
      if (count < fewest || (count == fewest && x - start > widest)) {
        fewest = count;
        widest = x - start;
        best = (start + x) / 2;
      }
    }

    for (var i = 0; i <= 200; i++) {
      final x = from + i * step;
      final crossing =
          lines.where((l) => l.box.left < x && l.box.right > x).length;
      if (crossing == count) continue;
      close(x);
      start = x;
      count = crossing;
    }
    close(to);
    return best;
  }

  int _columnOf(OcrLine line) =>
      _borders.where((b) => line.box.center.dx > b).length;

  List<String> _toCells(List<OcrLine> row) {
    final cells = List.filled(_borders.length + 1, '');
    for (final line in row) {
      final c = _columnOf(line);
      cells[c] = '${cells[c]} ${line.text.trim()}'.trim();
    }
    return cells;
  }

  List<List<String>> _readBody(List<OcrLine> header, List<OcrLine> lines) {
    final rows =
        _groupRows(lines.where((l) => _columnOf(l) >= _labelColumns).toList());
    if (rows.isEmpty) return [];
    final cells = rows.map(_toCells).toList();
    final y = [
      for (final row in rows)
        row.map((l) => l.box.center.dy).reduce((a, b) => a + b) / row.length,
    ];
    final top = header.map((l) => l.box.bottom).reduce(math.max);
    for (var c = 0; c < _labelColumns; c++) {
      final labels = _labelsIn(lines.where((l) => _columnOf(l) == c).toList());
      if (labels.isEmpty) continue;
      final starts = _groupStarts(labels, y, _startCues(cells, y), top);
      for (var i = 0; i < labels.length; i++) {
        final end = i + 1 < labels.length ? starts[i + 1] : cells.length;
        for (var r = starts[i]; r < end; r++) {
          cells[r][c] = labels[i].text;
        }
      }
    }
    _joinOpenBrackets(cells);
    return cells;
  }

  /// Day and meal labels of one column, top to bottom. "Tue" printed above
  /// "1, 15, 29" becomes one label.
  List<({String text, double y})> _labelsIn(List<OcrLine> lines) {
    lines.sort((a, b) => a.box.top.compareTo(b.box.top));
    final labels = <({String text, double y})>[];
    bool isName(DayLabel d) => d.days.isEmpty && d.dates.isEmpty;
    for (var i = 0; i < lines.length; i++) {
      final text = lines[i].text.trim();
      final day = DayLabel.tryParse(text);
      if (day == null && MealLabel.tryParse(text) == null) continue;
      final next = i + 1 < lines.length ? lines[i + 1] : null;
      final nextDay = next == null ? null : DayLabel.tryParse(next.text);
      if (day != null &&
          nextDay != null &&
          isName(day) != isName(nextDay) &&
          next!.box.top - lines[i].box.bottom < _height * 1.2) {
        labels.add((
          text: '$text ${next.text.trim()}',
          y: (lines[i].box.top + next.box.bottom) / 2,
        ));
        i++;
      } else {
        labels.add((text: text, y: lines[i].box.center.dy));
      }
    }
    return labels;
  }

  /// How much each row looks like the start of a group: groups open with every
  /// column filled, after a sparser row or a wider gap.
  List<double> _startCues(List<List<String>> cells, List<double> y) {
    int filled(int r) =>
        cells[r].skip(_labelColumns).where((c) => c.isNotEmpty).length;
    final pitch = _pitch(y);
    return [
      for (var r = 0; r < cells.length; r++)
        if (r == 0)
          1
        else
          (filled(r) - filled(r - 1)) / (_borders.length + 1 - _labelColumns) +
              ((y[r] - y[r - 1]) / pitch - 1).clamp(0.0, 1.0),
    ];
  }

  /// The usual distance between neighbouring rows.
  double _pitch(List<double> y) {
    if (y.length < 2) return _height * 1.3;
    final gaps = [for (var r = 1; r < y.length; r++) y[r] - y[r - 1]]..sort();
    return math.max(gaps[gaps.length ~/ 2], 1);
  }

  /// The first row of each label's group. Labels sit either beside the first
  /// row of their group or, in merged cells, halfway down it.
  List<int> _groupStarts(List<({String text, double y})> labels,
      List<double> y, List<double> cues, double top) {
    int rowAt(double position) {
      final row = y.indexWhere((value) => value >= position);
      return row < 0 ? y.length : row;
    }

    final pitch = _pitch(y);
    final atTop = [for (final l in labels) rowAt(l.y - _height * 0.7)];

    // A centred label is as far from the bottom of its group as from the top,
    // which gives every border in turn, starting below the heading. The cues
    // then correct small errors so that they do not add up.
    final centred = <int>[0];
    var border = top;
    for (var i = 0; i + 1 < labels.length; i++) {
      final from = labels[i].y;
      final to = labels[i + 1].y;
      var bottom = 2 * from - border;
      if (bottom <= from || bottom >= to) bottom = (from + to) / 2;
      var best = rowAt(bottom);
      var bestScore = double.negativeInfinity;
      for (var r = math.max(centred.last + 1, 1); r < y.length; r++) {
        final between = (y[r - 1] + y[r]) / 2;
        if (between < from - _height || between > to) continue;
        final distance = (between - bottom).abs() / pitch;
        if (distance > 3) continue;
        final score = cues[r] - distance * 0.15;
        if (score > bestScore) {
          bestScore = score;
          best = r;
        }
      }
      centred.add(math.max(best, centred.last));
      border = best > 0 && best < y.length ? (y[best - 1] + y[best]) / 2 : bottom;
    }

    // Dishes above the first label can only mean centred labels.
    if (labels.first.y - y.first > _height * 0.8) return centred;
    double total(List<int> starts) => starts
        .where((r) => r < cues.length)
        .fold(0, (sum, r) => sum + cues[r]);
    return total(centred) > total(atTop) + 0.01 ? centred : atTop;
  }

  /// "Medu Vada (big size 3 pcs," continued by "if not 4 pcs)" is one dish.
  void _joinOpenBrackets(List<List<String>> cells) {
    for (var c = _labelColumns; c <= _borders.length; c++) {
      for (var r = 0; r + 1 < cells.length; r++) {
        final text = cells[r][c];
        if (text.lastIndexOf('(') <= text.lastIndexOf(')')) continue;
        final next = cells[r + 1][c];
        final close = next.indexOf(')');
        if (close < 0 || next.substring(0, close).contains('(')) continue;
        cells[r][c] = '$text $next';
        cells[r + 1][c] = '';
      }
    }
  }
}
