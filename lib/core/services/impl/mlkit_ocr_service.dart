import 'dart:io';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import '../../../models/models.dart';
import '../../utils/date_utils.dart';
import '../ocr_service.dart';

/// Concrete OCR implementation using Google ML Kit on-device text recognition.
///
/// ## Menu Parsing Strategy
/// The parser uses a line-by-line state machine that recognises:
///   • **Date headers** — lines matching a date pattern, e.g. "01 July 2026",
///     "Monday, 1 July", "01/07/2026", "July 1" etc.
///   • **Meal section headers** — lines that start with (or are) a meal keyword:
///     Breakfast, Lunch, Snacks / Evening Snacks, Dinner / Supper.
///   • **Food item lines** — comma-separated or newline-separated food names.
///
/// ## PDF Support
/// `google_mlkit_text_recognition` works on image files only.  For PDFs
/// the user should convert to image before importing.  [extractFromPdf]
/// returns an [OcrResult.failure] with a friendly explanation.
class MlKitOcrService implements OcrService {
  // ─── OCR ─────────────────────────────────────────────────────────────────

  @override
  Future<OcrResult> extractFromImage(String imagePath) async {
    final inputImage = InputImage.fromFilePath(imagePath);
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);

    try {
      final recognized = await recognizer.processImage(inputImage);
      final raw        = recognized.text;
      if (raw.trim().isEmpty) {
        return OcrResult.failure(
          'No text detected. Ensure the image is clear and well-lit.',
        );
      }
      final processed = preprocessText(raw);
      final menus     = await parseMenuText(processed);
      return OcrResult(rawText: raw, parsedMenus: menus, success: true);
    } catch (e) {
      return OcrResult.failure('OCR failed: $e');
    } finally {
      await recognizer.close();
    }
  }

  @override
  Future<OcrResult> extractFromPdf(String pdfPath) async {
    // ML Kit cannot process PDFs directly.  The user must export/photograph
    // individual menu pages and import them as images.
    return OcrResult.failure(
      'PDF text extraction is not supported yet.\n'
      'Please take a clear photo of the menu and import it as an image.',
    );
  }

  @override
  Future<bool> isOcrAvailable() async {
    // ML Kit on-device recognition is available on Android and iOS.
    return Platform.isAndroid || Platform.isIOS;
  }

  // ─── Text Preprocessing ───────────────────────────────────────────────────

  @override
  String preprocessText(String rawText) {
    return rawText
        // Normalise line endings
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        // Remove vertical separators and decorative characters
        .replaceAll(RegExp(r'[|—=]+'), '')
        // Collapse multiple blank lines into one
        .replaceAll(RegExp(r'\n{3,}'), '\n\n')
        // Remove leading/trailing whitespace from each line
        .split('\n')
        .map((l) => l.trim())
        .join('\n')
        .trim();
  }

  // ─── Menu Parsing ─────────────────────────────────────────────────────────

  @override
  Future<List<DailyMenu>> parseMenuText(String rawText) async {
    final lines = rawText.split('\n').map((l) => l.trim()).toList();

    final Map<String, _DayBuilder> dayBuilders = {};
    String?      currentDate;
    MealType?    currentMeal;
    _DayBuilder? currentBuilder;

    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (line.isEmpty) continue;

      // ── Check for date header ─────────────────────────────────────────
      final date = _tryParseDate(line);
      if (date != null) {
        currentDate    = MealDateUtils.toIso(date);
        currentMeal    = null;
        currentBuilder = dayBuilders.putIfAbsent(
          currentDate,
          () => _DayBuilder(currentDate!),
        );
        continue;
      }

      // If no date context yet, skip
      if (currentDate == null || currentBuilder == null) continue;

      // ── Check for meal type header ────────────────────────────────────
      final meal = _tryParseMealType(line);
      if (meal != null) {
        currentMeal = meal;
        // Inline items may follow the meal header on the same line after ':'
        final colonIdx = line.indexOf(':');
        if (colonIdx != -1 && colonIdx < line.length - 1) {
          final inlineItems = line.substring(colonIdx + 1).trim();
          if (inlineItems.isNotEmpty) {
            _addItems(currentBuilder, currentMeal, inlineItems);
          }
        }
        continue;
      }

      // ── Food item line ────────────────────────────────────────────────
      if (currentMeal != null) {
        _addItems(currentBuilder, currentMeal, line);
      }
    }

    // Build final DailyMenu list
    return dayBuilders.values.map((b) => b.build()).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
  }

  // ─── Private Helpers ──────────────────────────────────────────────────────

  /// Tries to parse a date from [line]. Returns null if not a date line.
  DateTime? _tryParseDate(String line) {
    // Strip weekday prefix: "Monday, " / "Monday - " etc.
    final cleaned = line.replaceAll(RegExp(r'^[A-Za-z]+[,\s-]+'), '').trim();

    for (final pattern in _datePatterns) {
      final match = pattern.firstMatch(cleaned) ?? pattern.firstMatch(line);
      if (match == null) continue;
      final parsed = _parseDateFromMatch(match, pattern);
      if (parsed != null) return parsed;
    }
    return null;
  }

  static final List<RegExp> _datePatterns = [
    // "01 July 2026" / "1 Jul 2026"
    RegExp(r'^(\d{1,2})\s+([A-Za-z]+)\s+(\d{4})$', caseSensitive: false),
    // "July 01, 2026" / "July 1"
    RegExp(r'^([A-Za-z]+)\s+(\d{1,2})(?:,?\s+(\d{4}))?$', caseSensitive: false),
    // "01/07/2026" or "01-07-2026"
    RegExp(r'^(\d{1,2})[/\-](\d{1,2})[/\-](\d{4})$'),
    // "2026-07-01"
    RegExp(r'^(\d{4})-(\d{2})-(\d{2})$'),
  ];

  DateTime? _parseDateFromMatch(RegExpMatch match, RegExp pattern) {
    try {
      final src = pattern.pattern;
      if (src.startsWith(r'^(\d{1,2})\s+')) {
        // "DD Month YYYY"
        final day   = int.parse(match.group(1)!);
        final month = _monthFromName(match.group(2)!);
        final year  = int.tryParse(match.group(3) ?? '') ?? DateTime.now().year;
        if (month == 0) return null;
        return DateTime(year, month, day);
      }
      if (src.startsWith(r'^([A-Za-z]+)')) {
        // "Month DD [YYYY]"
        final month = _monthFromName(match.group(1)!);
        final day   = int.parse(match.group(2)!);
        final year  = int.tryParse(match.group(3) ?? '') ?? DateTime.now().year;
        if (month == 0) return null;
        return DateTime(year, month, day);
      }
      if (src.startsWith(r'^(\d{1,2})[/\-]')) {
        // "DD/MM/YYYY"
        final day   = int.parse(match.group(1)!);
        final month = int.parse(match.group(2)!);
        final year  = int.parse(match.group(3)!);
        return DateTime(year, month, day);
      }
      if (src.startsWith(r'^(\d{4})')) {
        // "YYYY-MM-DD"
        final year  = int.parse(match.group(1)!);
        final month = int.parse(match.group(2)!);
        final day   = int.parse(match.group(3)!);
        return DateTime(year, month, day);
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  int _monthFromName(String name) {
    const months = {
      'jan': 1, 'feb': 2, 'mar': 3,  'apr': 4,
      'may': 5, 'jun': 6, 'jul': 7,  'aug': 8,
      'sep': 9, 'oct': 10, 'nov': 11, 'dec': 12,
    };
    return months[name.toLowerCase().substring(0, 3)] ?? 0;
  }

  /// Returns the [MealType] if [line] is a meal header, else null.
  MealType? _tryParseMealType(String line) {
    final lower = line.toLowerCase();

    // Remove time annotations like "(7:30 AM)" before matching
    final stripped = lower.replaceAll(RegExp(r'\(.*?\)'), '').trim();

    if (_startsWith(stripped, ['breakfast', 'morning'])) {
      return MealType.breakfast;
    }
    if (_startsWith(stripped, ['lunch', 'afternoon'])) {
      return MealType.lunch;
    }
    if (_startsWith(stripped, ['snack', 'evening', 'tea time', 'high tea'])) {
      return MealType.snacks;
    }
    if (_startsWith(stripped, ['dinner', 'supper', 'night'])) {
      return MealType.dinner;
    }
    return null;
  }

  bool _startsWith(String s, List<String> prefixes) =>
      prefixes.any((p) => s == p || s.startsWith('$p:') || s.startsWith('$p '));

  /// Parses [itemsText] (comma- or newline-separated) and adds food items
  /// to the current meal in [builder].
  void _addItems(
    _DayBuilder builder,
    MealType mealType,
    String itemsText,
  ) {
    final parts = itemsText
        .split(RegExp(r'[,\n]+'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty && s.length > 1)
        // Filter out obvious non-food lines (numbers, short codes)
        .where((s) => !RegExp(r'^\d+$').hasMatch(s))
        .toList();

    for (final part in parts) {
      builder.addItem(mealType, part);
    }
  }
}

// ─── Builder helper ───────────────────────────────────────────────────────────

class _DayBuilder {
  final String date;
  final Map<MealType, List<String>> _itemNames = {};

  static const _defaultHours = {
    MealType.breakfast: 7,
    MealType.lunch:     12,
    MealType.snacks:    17,
    MealType.dinner:    20,
  };
  static const _defaultMinutes = {
    MealType.breakfast: 30,
    MealType.lunch:     30,
    MealType.snacks:    0,
    MealType.dinner:    0,
  };

  _DayBuilder(this.date);

  void addItem(MealType type, String name) {
    _itemNames.putIfAbsent(type, () => []).add(name);
  }

  DailyMenu build() {
    final meals = MealType.values.map((type) {
      final names = _itemNames[type] ?? [];
      final items = names.asMap().entries.map((e) {
        return FoodItem(
          id:           '${date}_${type.name}_${e.key}',
          name:         _toTitleCase(e.value),
          isVegetarian: true, // Default; can be refined later
        );
      }).toList();

      return Meal(
        id:       '${date}_${type.name}',
        type:     type,
        date:     date,
        hour:     _defaultHours[type]!,
        minute:   _defaultMinutes[type]!,
        items:    items,
        isReminderEnabled: true,
      );
    }).toList();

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
