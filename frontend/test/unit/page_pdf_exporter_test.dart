import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:let_note/core/utils/page_pdf_exporter.dart';
import 'package:let_note/domain/entities/note.dart';

void main() {
  test('exports a note as a PDF document', () async {
    final now = DateTime.utc(2026, 1, 2);
    final bytes = await PagePdfExporter.generate(
      Note(
        id: 'pdf-note',
        title: 'Project brief',
        bodyDelta: '# Scope\nWrite the first draft.',
        createdAt: now,
        updatedAt: now,
      ),
    );

    expect(utf8.decode(bytes.take(5).toList()), '%PDF-');
  });
}
