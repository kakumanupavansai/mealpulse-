import 'dart:io';
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:pdfx/pdfx.dart';
import 'package:path_provider/path_provider.dart';
import '../../../models/models.dart';
import '../../utils/date_utils.dart';
import '../ocr_service.dart';

/// Positional OCR line with bounding box info.
class _SpatialLine {
  final String text;
  final Rect boundingBox;
  final int pageIndex;

  _SpatialLine(this.text, this.boundingBox, this.pageIndex);
}

/// Concrete OCR implementation using Google ML Kit on-device text recognition.
class MlKitOcrService implements OcrService {
  @override
  Future<OcrResult> extractFromImage(String imagePath, {void Function(String)? onProgress}) async {
    onProgress?.call('Initializing OCR...');
    final inputImage = InputImage.fromFilePath(imagePath);
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);

    try {
      onProgress?.call('Scanning image...');
      final recognized = await recognizer.processImage(inputImage);
      final raw = recognized.text;
      if (raw.trim().isEmpty) {
        return OcrResult.failure(
          'No text detected. Ensure the image is clear and well-lit.',
        );
      }

      onProgress?.call('Parsing menus...');
      final spatialLines = _extractSpatialLines([recognized]);
      final menus = await _parseSpatialOrText(spatialLines, raw, onProgress: onProgress);
      return OcrResult(rawText: raw, parsedMenus: menus, success: true);
    } catch (e) {
      return OcrResult.failure('OCR failed: $e');
    } finally {
      await recognizer.close();
    }
  }

  @override
  Future<OcrResult> extractFromImages(List<String> imagePaths, {void Function(String)? onProgress}) async {
    onProgress?.call('Initializing OCR...');
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    final StringBuffer allRawText = StringBuffer();
    final List<RecognizedText> recognizedPages = [];

    try {
      for (int i = 0; i < imagePaths.length; i++) {
        onProgress?.call('Scanning image ${i + 1} of ${imagePaths.length}...');
        final inputImage = InputImage.fromFilePath(imagePaths[i]);
        final recognized = await recognizer.processImage(inputImage);
        recognizedPages.add(recognized);
        allRawText.writeln(recognized.text);
        allRawText.writeln();
      }

      final raw = allRawText.toString();
      if (raw.trim().isEmpty) {
        return OcrResult.failure(
          'No text detected in images. Ensure the images are clear and well-lit.',
        );
      }

      onProgress?.call('Parsing menus...');
      final spatialLines = _extractSpatialLines(recognizedPages);
      final menus = await _parseSpatialOrText(spatialLines, raw, onProgress: onProgress);
      return OcrResult(rawText: raw, parsedMenus: menus, success: true);
    } catch (e) {
      return OcrResult.failure('OCR failed: $e');
    } finally {
      await recognizer.close();
    }
  }

  @override
  Future<OcrResult> extractFromPdf(String pdfPath, {void Function(String)? onProgress}) async {
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    PdfDocument? document;
    final tempImages = <File>[];
    final List<RecognizedText> recognizedPages = [];
    final StringBuffer allRawText = StringBuffer();

    try {
      document = await PdfDocument.openFile(pdfPath);
      final pageCount = document.pagesCount;
      final tempDir = await getTemporaryDirectory();

      for (int i = 1; i <= pageCount; i++) {
        final page = await document.getPage(i);
        onProgress?.call('Rendering page $i of $pageCount...');
        final pageImage = await page.render(
          width: page.width * 2.0,
          height: page.height * 2.0,
          format: PdfPageImageFormat.jpeg,
        );
        await page.close();

        if (pageImage != null) {
          onProgress?.call('Scanning page $i of $pageCount...');
          final tempFile = File('${tempDir.path}/temp_pdf_page_$i.jpg');
          await tempFile.writeAsBytes(pageImage.bytes);
          tempImages.add(tempFile);

          final inputImage = InputImage.fromFilePath(tempFile.path);
          final recognized = await recognizer.processImage(inputImage);
          recognizedPages.add(recognized);
          allRawText.writeln(recognized.text);
          allRawText.writeln();
        }
      }

      final raw = allRawText.toString();
      if (raw.trim().isEmpty) {
        return OcrResult.failure(
          'No text detected in PDF. Ensure the PDF contains recognizable text or clear images.',
        );
      }

      onProgress?.call('Parsing menus...');
      final spatialLines = _extractSpatialLines(recognizedPages);
      final menus = await _parseSpatialOrText(spatialLines, raw, onProgress: onProgress);
      return OcrResult(rawText: raw, parsedMenus: menus, success: true);
    } catch (e) {
      return OcrResult.failure('Unable to process PDF: $e');
    } finally {
      await recognizer.close();
      if (document != null) await document.close();
      for (final file in tempImages) {
        if (await file.exists()) {
          try {
            await file.delete();
          } catch (_) {}
        }
      }
    }
  }

  @override
  Future<bool> isOcrAvailable() async {
    return Platform.isAndroid || Platform.isIOS;
  }

  @override
  String preprocessText(String rawText) {
    return rawText
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .replaceAll(RegExp(r'[|—=]+'), '')
        .replaceAll(RegExp(r'\n{3,}'), '\n\n')
        .split('\n')
        .map((l) => l.trim())
        .join('\n')
        .trim();
  }

  List<_SpatialLine> _extractSpatialLines(List<RecognizedText> pages) {
    final List<_SpatialLine> lines = [];
    for (int p = 0; p < pages.length; p++) {
      for (final block in pages[p].blocks) {
        for (final line in block.lines) {
          final text = line.text.trim();
          if (text.isNotEmpty) {
            lines.add(_SpatialLine(text, line.boundingBox, p));
          }
        }
      }
    }
    return lines;
  }

  Future<List<DailyMenu>> _parseSpatialOrText(
    List<_SpatialLine> spatialLines,
    String rawText, {
    void Function(String)? onProgress,
  }) async {
    // Attempt table extraction per page using spatial coordinates
    final spatialMenus = _parseTableFromSpatialLines(spatialLines);
    if (spatialMenus.isNotEmpty && _hasSufficientData(spatialMenus)) {
      return spatialMenus;
    }

    // Fallback to sequential parsing
    return parseMenuText(preprocessText(rawText), onProgress: onProgress);
  }

  bool _hasSufficientData(List<DailyMenu> menus) {
    int totalItems = 0;
    for (final m in menus) {
      for (final meal in m.meals) {
        totalItems += meal.items.length;
      }
    }
    return menus.isNotEmpty && totalItems >= menus.length * 2;
  }

  List<DailyMenu> _parseTableFromSpatialLines(List<_SpatialLine> lines) {
    final Map<int, List<_SpatialLine>> pageMap = {};
    for (final line in lines) {
      pageMap.putIfAbsent(line.pageIndex, () => []).add(line);
    }

    final Map<String, _DayBuilder> dayBuilders = {};

    for (final pageIndex in pageMap.keys) {
      final pageLines = pageMap[pageIndex]!;
      pageLines.sort((a, b) => a.boundingBox.top.compareTo(b.boundingBox.top));

      // 1. Find meal header columns across X coordinates
      final Map<MealType, Rect> mealHeaders = {};
      for (final line in pageLines) {
        final meal = _tryParseMealType(line.text);
        if (meal != null && !mealHeaders.containsKey(meal)) {
          mealHeaders[meal] = line.boundingBox;
        }
      }

      if (mealHeaders.length < 2) {
        // Not enough horizontal columns, skip spatial parse for this page
        continue;
      }

      // Order meal columns left to right
      final sortedMealTypes = mealHeaders.keys.toList()
        ..sort((a, b) => mealHeaders[a]!.left.compareTo(mealHeaders[b]!.left));

      // 2. Identify vertical Date Rows (by Y coordinate)
      final List<_DateRowSpec> dateRows = [];
      for (final line in pageLines) {
        final dates = _tryParseMultipleDates(line.text);
        if (dates.isNotEmpty) {
          dateRows.add(_DateRowSpec(dates, line.boundingBox.top));
        }
      }

      if (dateRows.isEmpty) continue;

      dateRows.sort((a, b) => a.topY.compareTo(b.topY));

      // 3. Assign item lines to appropriate Date Row and Meal Column
      for (int i = 0; i < pageLines.length; i++) {
        final line = pageLines[i];
        final text = line.text.trim();

        // Skip lines that are meal or date headers
        if (_tryParseMealType(text) != null || _tryParseMultipleDates(text).isNotEmpty) {
          continue;
        }

        // Determine date row by Y position
        _DateRowSpec? targetRow;
        for (int r = 0; r < dateRows.length; r++) {
          final current = dateRows[r];
          final nextY = (r + 1 < dateRows.length) ? dateRows[r + 1].topY : double.infinity;
          if (line.boundingBox.top >= current.topY - 15 && line.boundingBox.top < nextY - 5) {
            targetRow = current;
            break;
          }
        }

        if (targetRow == null) continue;

        // Determine meal column by X position
        final centerX = line.boundingBox.center.dx;
        MealType? targetMeal;
        double minDistance = double.infinity;
        for (final meal in sortedMealTypes) {
          final headerBox = mealHeaders[meal]!;
          final dist = (centerX - headerBox.center.dx).abs();
          if (dist < minDistance) {
            minDistance = dist;
            targetMeal = meal;
          }
        }

        if (targetMeal == null) continue;

        // Determine category (Veg, Non-Veg, Special) & extract items
        final categoryAndItems = _parseCategoryAndItems(text);
        final category = categoryAndItems.category;
        final items = categoryAndItems.items;

        for (final d in targetRow.dates) {
          final isoDate = MealDateUtils.toIso(d);
          final builder = dayBuilders.putIfAbsent(isoDate, () => _DayBuilder(isoDate));
          for (final item in items) {
            builder.addItem(targetMeal, item, category: category);
          }
        }
      }
    }

    return dayBuilders.values.map((b) => b.build()).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
  }

  @override
  Future<List<DailyMenu>> parseMenuText(
    String rawText, {
    String? fallbackDate,
    void Function(String)? onProgress,
  }) async {
    final lines = rawText.split('\n').map((l) => l.trim()).toList();

    final Map<String, _DayBuilder> dayBuilders = {};
    List<String> currentDates = [];
    MealType? currentMeal;
    String currentCategory = 'Veg';

    if (fallbackDate != null) {
      currentDates = [fallbackDate];
      dayBuilders.putIfAbsent(
        fallbackDate,
        () => _DayBuilder(fallbackDate),
      );
    }

    for (var i = 0; i < lines.length; i++) {
      String line = lines[i];
      if (line.isEmpty) continue;

      // ── Check for date header ─────────────────────────────────────────
      final dates = _tryParseMultipleDates(line);
      if (dates.isNotEmpty) {
        currentDates = [];
        for (final d in dates) {
          final isoDate = MealDateUtils.toIso(d);
          currentDates.add(isoDate);
          dayBuilders.putIfAbsent(
            isoDate,
            () => _DayBuilder(isoDate),
          );
        }

        final cleanedLine = line.replaceAll(RegExp(r'^[A-Za-z]+\s*[,\-]\s*'), '').trim();
        String remainingLine = cleanedLine;
        for (final pattern in _datePatterns) {
          final match = pattern.firstMatch(cleanedLine) ?? pattern.firstMatch(line);
          if (match != null) {
            remainingLine = remainingLine.substring(match.end).trim();
            break;
          }
        }

        if (remainingLine.isEmpty) {
          continue;
        }
        line = remainingLine;
      }

      if (currentDates.isEmpty) continue;

      // ── Check for meal type header ────────────────────────────────────
      final meal = _tryParseMealType(line);
      if (meal != null) {
        currentMeal = meal;
        currentCategory = 'Veg'; // Reset category default per meal

        final colonIdx = line.indexOf(':');
        if (colonIdx != -1 && colonIdx < line.length - 1) {
          final inlineItems = line.substring(colonIdx + 1).trim();
          if (inlineItems.isNotEmpty) {
            final parsed = _parseCategoryAndItems(inlineItems);
            for (final d in currentDates) {
              _addItems(dayBuilders[d]!, currentMeal, parsed.items, category: parsed.category);
            }
          }
        }
        continue;
      }

      // ── Food item line ────────────────────────────────────────────────
      if (currentMeal != null) {
        final parsed = _parseCategoryAndItems(line, defaultCategory: currentCategory);
        if (parsed.items.isEmpty && _isStandaloneCategoryHeader(line)) {
          currentCategory = parsed.category;
          continue;
        }
        currentCategory = parsed.category;

        for (final d in currentDates) {
          _addItems(dayBuilders[d]!, currentMeal, parsed.items, category: currentCategory);
        }
      }
    }

    onProgress?.call('Building monthly menus...');
    return dayBuilders.values.map((b) => b.build()).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
  }

  // ─── Private Helpers ──────────────────────────────────────────────────────

  List<DateTime> _tryParseMultipleDates(String line) {
    // Comma-separated day numbers: "01, 15, 29" or "01, 15, 29 July 2026"
    final multiMatch = RegExp(r'^([A-Za-z]{3}\s*)?(\d{1,2}(?:\s*,\s*\d{1,2})+)(?:\s+([A-Za-z]+))?(?:\s+(\d{4}))?$', caseSensitive: false).firstMatch(line.trim());
    if (multiMatch != null) {
      final daysStr = multiMatch.group(2)!;
      final monthStr = multiMatch.group(3);
      final yearStr = multiMatch.group(4);

      final month = monthStr != null ? _monthFromName(monthStr) : DateTime.now().month;
      final year = yearStr != null ? int.parse(yearStr) : DateTime.now().year;

      if (month > 0) {
        final dayParts = daysStr.split(',');
        final result = <DateTime>[];
        for (final p in dayParts) {
          final d = int.tryParse(p.trim());
          if (d != null && d >= 1 && d <= 31) {
            result.add(DateTime(year, month, d));
          }
        }
        if (result.isNotEmpty) return result;
      }
    }

    final cleaned = line.replaceAll(RegExp(r'^[A-Za-z]+\s*[,\-]\s*'), '').trim();
    for (final pattern in _datePatterns) {
      final match = pattern.firstMatch(cleaned) ?? pattern.firstMatch(line);
      if (match == null) continue;
      final parsed = _parseDateFromMatch(match, pattern);
      if (parsed != null) return [parsed];
    }
    return [];
  }

  static final List<RegExp> _datePatterns = [
    RegExp(r'^(\d{1,2})\s+([A-Za-z]+)\s+(\d{4})$', caseSensitive: false),
    RegExp(r'^([A-Za-z]+)\s+(\d{1,2})(?:,?\s+(\d{4}))?$', caseSensitive: false),
    RegExp(r'^(\d{1,2})[/\-](\d{1,2})[/\-](\d{4})$'),
    RegExp(r'^(\d{4})-(\d{2})-(\d{2})$'),
  ];

  DateTime? _parseDateFromMatch(RegExpMatch match, RegExp pattern) {
    try {
      final src = pattern.pattern;
      if (src.startsWith(r'^(\d{1,2})\s+')) {
        final day = int.parse(match.group(1)!);
        final month = _monthFromName(match.group(2)!);
        final year = int.tryParse(match.group(3) ?? '') ?? DateTime.now().year;
        if (month == 0) return null;
        return DateTime(year, month, day);
      }
      if (src.startsWith(r'^([A-Za-z]+)')) {
        final month = _monthFromName(match.group(1)!);
        final day = int.parse(match.group(2)!);
        final year = int.tryParse(match.group(3) ?? '') ?? DateTime.now().year;
        if (month == 0) return null;
        return DateTime(year, month, day);
      }
      if (src.startsWith(r'^(\d{1,2})[/\-]')) {
        final day = int.parse(match.group(1)!);
        final month = int.parse(match.group(2)!);
        final year = int.parse(match.group(3)!);
        return DateTime(year, month, day);
      }
      if (src.startsWith(r'^(\d{4})')) {
        final year = int.parse(match.group(1)!);
        final month = int.parse(match.group(2)!);
        final day = int.parse(match.group(3)!);
        return DateTime(year, month, day);
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  int _monthFromName(String name) {
    const months = {
      'jan': 1, 'feb': 2, 'mar': 3, 'apr': 4,
      'may': 5, 'jun': 6, 'jul': 7, 'aug': 8,
      'sep': 9, 'oct': 10, 'nov': 11, 'dec': 12,
    };
    return months[name.toLowerCase().substring(0, 3)] ?? 0;
  }

  MealType? _tryParseMealType(String line) {
    final lower = line.toLowerCase();
    final stripped = lower
        .replaceAll(RegExp(r'\(.*?\)'), '')
        .replaceAll(RegExp(r'[^a-z\s]'), ' ')
        .trim();

    if (_startsWith(stripped, ['breakfast', 'morning'])) return MealType.breakfast;
    if (_startsWith(stripped, ['lunch', 'afternoon'])) return MealType.lunch;
    if (_startsWith(stripped, ['snack', 'snacks', 'evening', 'tea time', 'high tea'])) return MealType.snacks;
    if (_startsWith(stripped, ['dinner', 'supper', 'night'])) return MealType.dinner;
    return null;
  }

  bool _startsWith(String s, List<String> prefixes) =>
      prefixes.any((p) => s == p || s.startsWith('$p '));

  bool _isStandaloneCategoryHeader(String line) {
    final lower = line.trim().toLowerCase().replaceAll(RegExp(r'[^a-z\s]'), '');
    return lower == 'veg' ||
        lower == 'non veg' ||
        lower == 'nonveg' ||
        lower == 'special' ||
        lower == 'regular veg' ||
        lower == 'vegetarian' ||
        lower == 'non vegetarian' ||
        lower == 'nonvegetarian' ||
        lower == 'special menu';
  }

  _ParsedCategoryLine _parseCategoryAndItems(String text, {String defaultCategory = 'Veg'}) {
    String category = defaultCategory;
    String cleanText = text;

    final upper = text.toUpperCase().trim();

    // Check for inline category prefix (e.g. "Non-Veg: Chicken Curry")
    if (upper.startsWith('NON VEG:') || upper.startsWith('NON-VEG:') ||
        upper.startsWith('NONVEG:') || upper.startsWith('NON VEGETARIAN:') ||
        upper.startsWith('NON-VEGETARIAN:')) {
      category = 'Non-Veg';
      cleanText = text.substring(text.indexOf(':') + 1).trim();
    } else if (upper.startsWith('SPECIAL:') || upper.startsWith('SPECIAL MENU:')) {
      category = 'Special';
      cleanText = text.substring(text.indexOf(':') + 1).trim();
    } else if (upper.startsWith('VEG:') || upper.startsWith('REGULAR VEG:') ||
               upper.startsWith('VEGETARIAN:')) {
      category = 'Veg';
      cleanText = text.substring(text.indexOf(':') + 1).trim();
    } else if (upper == 'NON VEG' || upper == 'NON-VEG' || upper == 'NONVEG' ||
               upper == 'NON VEGETARIAN' || upper == 'NON-VEGETARIAN' ||
               upper == 'NONVEGETARIAN') {
      category = 'Non-Veg';
      cleanText = '';
    } else if (upper == 'SPECIAL' || upper == 'SPECIAL MENU') {
      category = 'Special';
      cleanText = '';
    } else if (upper == 'VEG' || upper == 'REGULAR VEG' || upper == 'VEGETARIAN') {
      category = 'Veg';
      cleanText = '';
    }

    // Split on commas, newlines, or semicolons
    final parts = cleanText
        .split(RegExp(r'[,;\n]+'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty && s.length > 1)
        .where((s) => !RegExp(r'^\d+$').hasMatch(s))
        // Strip leading bullet characters that OCR may produce
        .map((s) => s.replaceFirst(RegExp(r'^[-•·*]+\s*'), ''))
        .where((s) => s.isNotEmpty)
        .toList();

    return _ParsedCategoryLine(category, parts);
  }

  void _addItems(
    _DayBuilder builder,
    MealType mealType,
    List<String> itemNames, {
    String category = 'Veg',
  }) {
    for (final name in itemNames) {
      builder.addItem(mealType, name, category: category);
    }
  }
}

class _DateRowSpec {
  final List<DateTime> dates;
  final double topY;
  _DateRowSpec(this.dates, this.topY);
}

class _ParsedCategoryLine {
  final String category;
  final List<String> items;
  _ParsedCategoryLine(this.category, this.items);
}

class _DayBuilder {
  final String date;
  final Map<MealType, List<_ItemCategory>> _items = {};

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

  void addItem(MealType type, String name, {String category = 'Veg'}) {
    String finalCat = category;
    if (finalCat == 'Veg') {
      final lower = name.toLowerCase();
      if (lower.contains('egg') || lower.contains('chicken') || lower.contains('fish') ||
          lower.contains('mutton') || lower.contains('omelette') || lower.contains('meat') ||
          lower.contains('prawn')) {
        finalCat = 'Non-Veg';
      }
    }
    final cleanName = name.trim();
    if (cleanName.isEmpty) return;
    final list = _items.putIfAbsent(type, () => []);
    // Deduplicate within the same (meal, category) pair.
    // Two entries are considered duplicates if they have the same name (case-insensitive)
    // AND the same resolved category.
    final lowerName = cleanName.toLowerCase();
    final isDuplicate = list.any((existing) =>
        existing.name.toLowerCase() == lowerName && existing.category == finalCat);
    if (isDuplicate) return;
    list.add(_ItemCategory(cleanName, finalCat));
  }

  DailyMenu build() {
    final meals = <Meal>[];

    for (final type in MealType.values) {
      final catItems = _items[type];
      if (catItems == null || catItems.isEmpty) continue;

      final items = catItems.asMap().entries.map((e) {
        final itemCat = e.value;
        final isVeg = itemCat.category == 'Veg';
        return FoodItem(
          id: '${date}_${type.name}_${e.key}',
          name: _toTitleCase(itemCat.name),
          isVegetarian: isVeg,
          category: itemCat.category,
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

  String _toTitleCase(String s) {
    if (s.isEmpty) return s;
    return s.split(' ').map((w) {
      if (w.isEmpty) return w;
      return w[0].toUpperCase() + w.substring(1).toLowerCase();
    }).join(' ');
  }
}

class _ItemCategory {
  final String name;
  final String category;
  _ItemCategory(this.name, this.category);
}
