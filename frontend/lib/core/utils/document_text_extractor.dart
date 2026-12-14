import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

import 'pdf_text_extractor.dart';

/// Extracts readable text from common document, spreadsheet, and text formats.
/// All parsing happens locally; source files are never uploaded.
class DocumentTextExtractor {
  DocumentTextExtractor._();

  static Future<String> extract(String fileName, Uint8List bytes) async {
    if (bytes.isEmpty) {
      throw const FormatException('The selected file is empty.');
    }
    final extension = fileName.split('.').last.toLowerCase();
    final text = switch (extension) {
      'pdf' => _extractPdf(bytes),
      'docx' || 'docm' => _extractWord(bytes),
      'xlsx' || 'xlsm' => _extractSpreadsheet(bytes),
      'pptx' || 'pptm' => _extractPresentation(bytes),
      'odt' || 'ods' || 'odp' => _extractOpenDocument(bytes, extension),
      'csv' ||
      'tsv' ||
      'txt' ||
      'md' ||
      'markdown' ||
      'log' => _decodeText(bytes),
      'html' || 'htm' => _extractHtml(bytes),
      'json' => _extractJson(bytes),
      'xml' => _extractXmlText(bytes),
      'rtf' => _extractRtf(bytes),
      'doc' || 'xls' || 'ppt' => throw FormatException(
        'Legacy .$extension files are not supported. Save this file as .${switch (extension) {
          'doc' => 'docx',
          'xls' => 'xlsx',
          _ => 'pptx',
        }} and try again.',
      ),
      _ => throw FormatException('The .$extension format is not supported.'),
    };

    final normalized = text.trim();
    if (normalized.isEmpty) {
      throw const FormatException(
        'No selectable text was found. This may be a scanned document or image-only PDF.',
      );
    }
    return normalized;
  }

  static String _extractPdf(Uint8List bytes) {
    return PdfTextExtractor.extract(bytes);
  }

  static String _extractWord(Uint8List bytes) {
    final archive = _decodeArchive(bytes);
    final document = archive.findFile('word/document.xml');
    if (document == null) {
      throw const FormatException('This Word file has no document body.');
    }
    final xml = _parseXml(document.content);
    return _elements(xml, 'p')
        .map(
          (paragraph) =>
              _elements(paragraph, 't').map((text) => text.innerText).join(),
        )
        .where((paragraph) => paragraph.trim().isNotEmpty)
        .join('\n');
  }

  static String _extractSpreadsheet(Uint8List bytes) {
    final archive = _decodeArchive(bytes);
    final sharedStringsFile = archive.findFile('xl/sharedStrings.xml');
    final sharedStrings = sharedStringsFile == null
        ? <String>[]
        : _elements(_parseXml(sharedStringsFile.content), 'si')
              .map(
                (item) =>
                    _elements(item, 't').map((text) => text.innerText).join(),
              )
              .toList();

    final sheets =
        archive.files
            .where(
              (file) =>
                  RegExp(r'^xl/worksheets/sheet\d+\.xml$').hasMatch(file.name),
            )
            .toList()
          ..sort(
            (a, b) => _sheetNumber(a.name).compareTo(_sheetNumber(b.name)),
          );
    if (sheets.isEmpty) {
      throw const FormatException(
        'This spreadsheet has no readable worksheets.',
      );
    }

    final output = <String>[];
    for (var sheetIndex = 0; sheetIndex < sheets.length; sheetIndex++) {
      output.add('Sheet ${sheetIndex + 1}');
      final sheet = _parseXml(sheets[sheetIndex].content);
      for (final row in _elements(sheet, 'row')) {
        final values = <String>[];
        for (final cell in _directElements(row, 'c')) {
          final type = cell.getAttribute('t') ?? '';
          final valueElements = _directElements(cell, 'v').toList();
          final value = valueElements.isEmpty
              ? ''
              : valueElements.first.innerText;
          if (type == 's') {
            final index = int.tryParse(value);
            values.add(
              index != null && index >= 0 && index < sharedStrings.length
                  ? sharedStrings[index]
                  : '',
            );
          } else if (type == 'inlineStr') {
            values.add(
              _elements(cell, 't').map((item) => item.innerText).join(),
            );
          } else if (type == 'b') {
            values.add(value == '1' ? 'TRUE' : 'FALSE');
          } else {
            values.add(value);
          }
        }
        if (values.any((value) => value.isNotEmpty)) {
          output.add(values.join(' | '));
        }
      }
      output.add('');
    }
    return output.join('\n');
  }

  static String _extractPresentation(Uint8List bytes) {
    final archive = _decodeArchive(bytes);
    final slides =
        archive.files
            .where(
              (file) =>
                  RegExp(r'^ppt/slides/slide\d+\.xml$').hasMatch(file.name),
            )
            .toList()
          ..sort(
            (a, b) => _sheetNumber(a.name).compareTo(_sheetNumber(b.name)),
          );
    final output = <String>[];
    for (var i = 0; i < slides.length; i++) {
      final xml = _parseXml(slides[i].content);
      final lines = _elements(xml, 'p')
          .map(
            (paragraph) =>
                _elements(paragraph, 't').map((run) => run.innerText).join(),
          )
          .where((line) => line.trim().isNotEmpty);
      final text = lines.join('\n');
      if (text.isNotEmpty) output.add('Slide ${i + 1}\n$text');
    }
    if (slides.isEmpty) {
      throw const FormatException('This presentation has no readable slides.');
    }
    return output.join('\n\n');
  }

  static String _extractOpenDocument(Uint8List bytes, String extension) {
    final archive = _decodeArchive(bytes);
    final content = archive.findFile('content.xml');
    if (content == null) {
      throw const FormatException(
        'This OpenDocument file has no readable content.',
      );
    }
    final xml = _parseXml(content.content);
    if (extension == 'ods') {
      final rows = <String>[];
      for (final row in _elements(xml, 'table-row')) {
        final cells = _directElements(row, 'table-cell');
        final values = cells.map((cell) {
          final paragraphs = [..._elements(cell, 'p'), ..._elements(cell, 'h')];
          return paragraphs.map((paragraph) => paragraph.innerText).join(' ');
        }).toList();
        if (values.any((value) => value.trim().isNotEmpty)) {
          rows.add(values.join(' | '));
        }
      }
      return rows.join('\n');
    }
    return _elements(xml, 'h')
        .followedBy(_elements(xml, 'p'))
        .map((element) => element.innerText.trim())
        .where((line) => line.isNotEmpty)
        .join('\n');
  }

  static String _extractHtml(Uint8List bytes) {
    final html = _decodeText(bytes)
        .replaceAll(
          RegExp(r'<(script|style)[^>]*>[\s\S]*?</\1>', caseSensitive: false),
          ' ',
        )
        .replaceAll(
          RegExp(r'<br\s*/?>|</(p|div|h[1-6]|li|tr)>', caseSensitive: false),
          '\n',
        )
        .replaceAll(RegExp(r'<[^>]*>'), ' ');
    return _decodeEntities(html).replaceAll(RegExp(r'[ \t]+'), ' ');
  }

  static String _extractJson(Uint8List bytes) {
    final value = jsonDecode(_decodeText(bytes));
    return const JsonEncoder.withIndent('  ').convert(value);
  }

  static String _extractXmlText(Uint8List bytes) {
    final xml = _parseXml(bytes);
    return xml.descendants
        .whereType<XmlText>()
        .map((node) => node.value.trim())
        .where((text) => text.isNotEmpty)
        .join('\n');
  }

  static String _extractRtf(Uint8List bytes) => _decodeText(bytes)
      .replaceAll(RegExp(r"\\'[0-9a-fA-F]{2}"), ' ')
      .replaceAll(RegExp(r'\\[a-zA-Z]+-?\d* ?'), ' ')
      .replaceAll(RegExp(r'[{}]'), ' ')
      .replaceAll(RegExp(r'\\\\'), r'\\')
      .replaceAll(RegExp(r'[ \t]+'), ' ');

  static Archive _decodeArchive(Uint8List bytes) {
    try {
      return ZipDecoder().decodeBytes(bytes);
    } catch (_) {
      throw const FormatException('The file is not a valid Office document.');
    }
  }

  static XmlDocument _parseXml(List<int> bytes) {
    try {
      return XmlDocument.parse(utf8.decode(bytes, allowMalformed: true));
    } catch (_) {
      throw const FormatException('The document contains invalid XML content.');
    }
  }

  static Iterable<XmlElement> _elements(XmlNode node, String localName) => node
      .descendants
      .whereType<XmlElement>()
      .where((element) => element.name.local == localName);

  static Iterable<XmlElement> _directElements(
    XmlElement node,
    String localName,
  ) => node.children.whereType<XmlElement>().where(
    (element) => element.name.local == localName,
  );

  static String _decodeText(Uint8List bytes) =>
      utf8.decode(bytes, allowMalformed: true).replaceFirst('\uFEFF', '');

  static String _decodeEntities(String value) => value.replaceAllMapped(
    RegExp(r'&(amp|lt|gt|quot|apos|nbsp);'),
    (match) => switch (match[1]) {
      'amp' => '&',
      'lt' => '<',
      'gt' => '>',
      'quot' => '"',
      'apos' => "'",
      'nbsp' => ' ',
      _ => match[0]!,
    },
  );

  static int _sheetNumber(String name) =>
      int.tryParse(RegExp(r'\d+').firstMatch(name)?.group(0) ?? '') ?? 0;
}
