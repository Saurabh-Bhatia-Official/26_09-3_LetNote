import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart' show ZLibEncoder;

import 'package:flutter_test/flutter_test.dart';
import 'package:let_note/core/utils/document_text_extractor.dart';
import 'package:let_note/core/utils/pdf_text_extractor.dart';

/// Builds a small, valid PDF with one Helvetica page and the given text lines.
Uint8List _buildPdf(
  List<String> lines, {
  bool encrypt = false,
  bool compress = false,
}) {
  final content = StringBuffer('BT /F1 14 Tf 72 760 Td 18 TL\n');
  for (final line in lines) {
    content
      ..write('(')
      ..write(
        line
            .replaceAll('\\', r'\\')
            .replaceAll('(', r'\(')
            .replaceAll(')', r'\)'),
      )
      ..write(') Tj T*\n');
  }
  content.write('ET');
  final contentBytes = latin1.encode(content.toString());
  final streamBytes = compress
      ? ZLibEncoder().encode(contentBytes)
      : Uint8List.fromList(contentBytes);
  final filter = compress ? ' /Filter /FlateDecode' : '';

  const header = '%PDF-1.4\n';
  final objects = <List<int>>[
    latin1.encode('1 0 obj\n<< /Type /Catalog /Pages 2 0 R >>\nendobj\n'),
    latin1.encode('2 0 obj\n<< /Type /Pages /Kids [3 0 R] /Count 1 >>\nendobj\n'),
    latin1.encode(
      '3 0 obj\n<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] '
      '/Resources << /Font << /F1 5 0 R >> >> /Contents 4 0 R >>\nendobj\n',
    ),
    [
      ...latin1.encode(
        '4 0 obj\n<< /Length ${streamBytes.length}$filter >>\nstream\n',
      ),
      ...streamBytes,
      ...latin1.encode('\nendstream\nendobj\n'),
    ],
    latin1.encode(
      '5 0 obj\n<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>\nendobj\n',
    ),
    if (encrypt) latin1.encode('6 0 obj\n<< /Filter /Standard >>\nendobj\n'),
  ];
  final trailerDict =
      '<< /Size ${objects.length + 1} /Root 1 0 R${encrypt ? ' /Encrypt 6 0 R' : ''} >>';

  final bytes = <int>[...latin1.encode(header)];
  final offsets = <int>[];
  for (final object in objects) {
    offsets.add(bytes.length);
    bytes.addAll(object);
  }
  final xrefStart = bytes.length;
  bytes.addAll(
    latin1.encode('xref\n0 ${objects.length + 1}\n0000000000 65535 f \n'),
  );
  for (final offset in offsets) {
    bytes.addAll(
      latin1.encode('${offset.toString().padLeft(10, '0')} 00000 n \n'),
    );
  }
  bytes.addAll(
    latin1.encode('trailer\n$trailerDict\nstartxref\n$xrefStart\n%%EOF\n'),
  );
  return Uint8List.fromList(bytes);
}

void main() {
  group('PdfTextExtractor', () {
    test('extracts text operators from a single page in order', () {
      final pdf = _buildPdf(['LetNote PDF import', 'Second line works']);

      final text = PdfTextExtractor.extract(pdf);

      expect(text, contains('LetNote PDF import'));
      expect(text, contains('Second line works'));
      expect(
        text.indexOf('LetNote PDF import'),
        lessThan(text.indexOf('Second line works')),
      );
    });

    test('decodes compressed (FlateDecode) content streams', () {
      final pdf = _buildPdf(['Compressed body text'], compress: true);

      expect(PdfTextExtractor.extract(pdf), contains('Compressed body text'));
    });

    test('rejects files that are not PDFs', () {
      expect(
        () =>
            PdfTextExtractor.extract(Uint8List.fromList(utf8.encode('hello'))),
        throwsFormatException,
      );
    });

    test('reports encrypted documents instead of returning noise', () {
      expect(
        () => PdfTextExtractor.extract(_buildPdf(['Secret'], encrypt: true)),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            contains('Password'),
          ),
        ),
      );
    });

    test(
      'DocumentTextExtractor routes .pdf files through the extractor',
      () async {
        final text = await DocumentTextExtractor.extract(
          'notes.pdf',
          _buildPdf(['Imported through the facade']),
        );

        expect(text, contains('Imported through the facade'));
      },
    );
  });
}
