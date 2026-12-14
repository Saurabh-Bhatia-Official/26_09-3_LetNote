import 'dart:convert';
import 'dart:typed_data';

import 'package:let_note/core/utils/pdf_text_extractor.dart';

void main() {
  final content = 'BT /F1 14 Tf 72 760 Td 18 TL\n(Hello) Tj T*\nET';
  final objects = <List<int>>[
    latin1.encode('1 0 obj\n<< /Type /Catalog /Pages 2 0 R >>\nendobj\n'),
    latin1.encode(
      '2 0 obj\n<< /Type /Pages /Kids [3 0 R] /Count 1 >>\nendobj\n',
    ),
    latin1.encode(
      '3 0 obj\n<< /Type /Page /Parent 2 0 R /Resources << /Font << /F1 5 0 R >> >> /Contents 4 0 R >>\nendobj\n',
    ),
    [
      ...latin1.encode('4 0 obj\n<< /Length ${content.length} >>\nstream\n'),
      ...latin1.encode(content),
      ...latin1.encode('\nendstream\nendobj\n'),
    ],
    latin1.encode('5 0 obj\n<< /Type /Font /Subtype /Type1 >>\nendobj\n'),
  ];
  final bytes = <int>[...latin1.encode('%PDF-1.4\n')];
  for (final o in objects) {
    bytes.addAll(o);
  }
  final xref = bytes.length;
  bytes.addAll(latin1.encode('xref\n0 6\n0000000000 65535 f \n'));
  for (var i = 0; i < 5; i++) {
    bytes.addAll(latin1.encode('0000000000 00000 n \n'));
  }
  bytes.addAll(
    latin1.encode(
      'trailer\n<< /Size 6 /Root 1 0 R >>\nstartxref\n$xref\n%%EOF\n',
    ),
  );
  // ignore: avoid_print
  print('RESULT=[${PdfTextExtractor.extract(Uint8List.fromList(bytes))}]');
}
