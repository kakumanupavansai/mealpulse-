import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:syncfusion_flutter_pdf/pdf.dart';

import 'ocr_table_builder.dart';

/// Reads the text stored inside a PDF, with its position on the page.
///
/// Menus exported from Excel or Word contain real text. Reading it directly is
/// exact, whereas rendering the page and recognising it can misread dishes.
/// Scanned PDFs hold only pictures and return few or no lines.
abstract final class PdfTextReader {
  static List<OcrLine> read(Uint8List bytes) {
    final document = PdfDocument(inputBytes: bytes);
    try {
      final lines = <OcrLine>[];
      for (final line in PdfTextExtractor(document).extractTextLines()) {
        // A cell split by a page break is drawn on both pages, partly outside
        // the visible area.
        final page = Offset.zero & document.pages[line.pageIndex].size;
        lines.addAll(_splitAtGaps(line).where((l) => page.contains(l.box.center)));
      }
      return lines;
    } finally {
      document.dispose();
    }
  }

  /// The extractor joins everything at the same height into one line, so a
  /// table row must be cut again wherever a column gap separates its words.
  static List<OcrLine> _splitAtGaps(TextLine line) {
    final words = line.wordCollection
        .where((w) => w.text.trim().isNotEmpty)
        .toList()
      ..sort((a, b) => a.bounds.left.compareTo(b.bounds.left));
    final result = <OcrLine>[];
    Rect? box;
    var text = '';
    void close() {
      if (box != null) result.add(OcrLine(text, box, line.pageIndex));
    }

    for (final word in words) {
      final bounds = word.bounds;
      if (box != null &&
          bounds.left - box.right < math.max(bounds.height, 1) * 0.8) {
        final touching = bounds.left - box.right < bounds.height * 0.08;
        text = touching ? '$text${word.text}' : '$text ${word.text}';
        box = box.expandToInclude(bounds);
      } else {
        close();
        box = bounds;
        text = word.text;
      }
    }
    close();
    return result;
  }
}
