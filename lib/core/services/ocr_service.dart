import '../../models/models.dart';

/// Result of an OCR extraction operation.
class OcrResult {
  final String rawText;
  final List<DailyMenu> parsedMenus;
  final bool success;
  final String? error;

  const OcrResult({
    required this.rawText,
    required this.parsedMenus,
    required this.success,
    this.error,
  });

  factory OcrResult.failure(String error) => OcrResult(
        rawText: '',
        parsedMenus: [],
        success: false,
        error: error,
      );
}

/// Stub service for OCR-based menu extraction.
/// Full implementation will use google_mlkit_text_recognition.
abstract class OcrService {
  /// Extracts text and parses meals from an image file at [imagePath].
  Future<OcrResult> extractFromImage(String imagePath, {void Function(String)? onProgress});

  /// Extracts text and parses meals from multiple image files.
  Future<OcrResult> extractFromImages(List<String> imagePaths, {void Function(String)? onProgress});

  /// Extracts text from a PDF file at [pdfPath] (page by page).
  Future<OcrResult> extractFromPdf(String pdfPath, {void Function(String)? onProgress});

  /// Parses a raw OCR text string into a structured list of [DailyMenu].
  Future<List<DailyMenu>> parseMenuText(String rawText, {String? fallbackDate, void Function(String)? onProgress});

  /// Returns true if the device supports on-device OCR.
  Future<bool> isOcrAvailable();

  /// Cleans and normalizes raw OCR text before parsing.
  String preprocessText(String rawText);
}
