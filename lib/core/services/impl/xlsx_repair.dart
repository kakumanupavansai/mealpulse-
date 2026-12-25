import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

/// Rewrites valid .xlsx details that the `excel` package fails on.
///
/// Files saved by Google Sheets, WPS Office, LibreOffice or export scripts are
/// valid, but the package can refuse them before any menu text is read.
abstract final class XlsxRepair {
  static final _absoluteTarget = RegExp(r'''(Target=["'])/xl/''');

  /// The package throws when a built-in number format id (below 164) is
  /// declared again as a custom one.
  static final _builtInFormat = RegExp(
    r'''<numFmt\b(?=[^>]*\bnumFmtId=["'](?:\d{1,2}|1[0-5]\d|16[0-3])["'])[^>]*?(?:/>|>\s*</numFmt>)''',
  );

  /// The package returns a formula's source instead of its saved result, so
  /// dates written as "=A4+1" are lost unless the formula is dropped.
  static final _formula = RegExp(r'<f\b[^>]*?(?:/>|>[^<]*</f>)');

  static Uint8List normalise(Uint8List bytes) {
    final source = ZipDecoder().decodeBytes(bytes);
    final result = Archive();
    for (final file in source.files) {
      if (!file.isFile) continue;
      final content = file.content as List<int>;
      final name = file.name;
      String Function(String)? edit;
      if (name == 'xl/_rels/workbook.xml.rels') {
        edit = (xml) => xml.replaceAllMapped(_absoluteTarget, (m) => m[1]!);
      } else if (name == 'xl/styles.xml') {
        edit = (xml) => xml.replaceAll(_builtInFormat, '');
      } else if (name.startsWith('xl/worksheets/') && name.endsWith('.xml')) {
        edit = (xml) => xml.replaceAll(_formula, '');
      }
      final data =
          edit == null ? content : utf8.encode(edit(utf8.decode(content)));
      result.addFile(ArchiveFile(name, data.length, data));
    }
    return Uint8List.fromList(ZipEncoder().encode(result)!);
  }
}
