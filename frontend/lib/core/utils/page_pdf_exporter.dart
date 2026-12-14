import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../constants/app_constants.dart';
import '../../domain/entities/note.dart';

class PagePdfExporter {
  PagePdfExporter._();

  static Future<List<int>> generate(Note note) async {
    final document = pw.Document();
    final title = note.title.trim().isEmpty
        ? 'Untitled note'
        : note.title.trim();

    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(48, 54, 48, 54),
        header: (context) => pw.Container(
          alignment: pw.Alignment.centerRight,
          margin: const pw.EdgeInsets.only(bottom: 18),
          child: pw.Text(
            AppConstants.appName,
            style: pw.TextStyle(color: PdfColors.grey600, fontSize: 9),
          ),
        ),
        footer: (context) => pw.Container(
          alignment: pw.Alignment.center,
          margin: const pw.EdgeInsets.only(top: 18),
          child: pw.Text(
            '${context.pageNumber} / ${context.pagesCount}',
            style: const pw.TextStyle(fontSize: 9),
          ),
        ),
        build: (context) => [
          pw.Text(
            title,
            style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 8),
          pw.Text(
            'Updated ${note.updatedAt.toLocal().toString().split('.').first}',
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
          ),
          pw.Divider(height: 28),
          if (note.bodyDelta.trim().isEmpty)
            pw.Text('')
          else
            ..._markdownWidgets(note.bodyDelta),
        ],
      ),
    );
    return document.save();
  }

  static List<pw.Widget> _markdownWidgets(String markdown) {
    final lines = markdown.replaceAll('\r\n', '\n').split('\n');
    final widgets = <pw.Widget>[];
    var inCode = false;
    final codeLines = <String>[];

    for (var index = 0; index < lines.length; index++) {
      final line = lines[index];
      if (line.trimLeft().startsWith('```')) {
        if (inCode) {
          widgets.add(
            pw.Container(
              width: double.infinity,
              margin: const pw.EdgeInsets.only(bottom: 8),
              padding: const pw.EdgeInsets.all(10),
              decoration: const pw.BoxDecoration(color: PdfColors.grey100),
              child: pw.Text(
                codeLines.join('\n'),
                style: pw.TextStyle(
                  font: pw.Font.courier(),
                  fontSize: 9,
                  lineSpacing: 2,
                ),
              ),
            ),
          );
          codeLines.clear();
          inCode = false;
        } else {
          inCode = true;
        }
        continue;
      }
      if (inCode) {
        codeLines.add(line);
        continue;
      }

      if (line.trim().isEmpty) {
        widgets.add(pw.SizedBox(height: 5));
        continue;
      }
      if (line.trimLeft().startsWith('|')) {
        final tableLines = <String>[];
        while (index < lines.length &&
            lines[index].trimLeft().startsWith('|')) {
          tableLines.add(lines[index]);
          index++;
        }
        index--;
        final dataLines = tableLines
            .where((row) => !RegExp(r'^\s*\|?\s*:?-{3,}').hasMatch(row))
            .toList();
        if (dataLines.isNotEmpty) {
          final parsedRows = dataLines.indexed.map((entry) {
            final rowIndex = entry.$1;
            final row = entry.$2;
            final rowStyle = pw.TextStyle(
              fontSize: 9,
              fontWeight: rowIndex == 0
                  ? pw.FontWeight.bold
                  : pw.FontWeight.normal,
            );
            final cells = row
                .trim()
                .replaceAll(RegExp(r'^\||\|$'), '')
                .split('|');
            return pw.TableRow(
              decoration: rowIndex == 0
                  ? const pw.BoxDecoration(color: PdfColors.grey200)
                  : null,
              children: cells
                  .map(
                    (cell) => pw.Padding(
                      padding: const pw.EdgeInsets.all(5),
                      child: pw.RichText(
                        text: pw.TextSpan(
                          text: '',
                          style: rowStyle,
                          children: _inlineSpans(cell.trim(), rowStyle),
                        ),
                      ),
                    ),
                  )
                  .toList(),
            );
          }).toList();
          widgets.add(
            pw.Container(
              margin: const pw.EdgeInsets.only(bottom: 8),
              child: pw.Table(
                border: pw.TableBorder.all(
                  color: PdfColors.grey400,
                  width: 0.5,
                ),
                children: parsedRows,
              ),
            ),
          );
        }
        continue;
      }
      if (RegExp(r'^\s*(---+|___+|\*\*\*+)\s*$').hasMatch(line)) {
        widgets.add(pw.Divider(color: PdfColors.grey500));
        continue;
      }

      final heading = RegExp(r'^(#{1,6})\s+(.*)$').firstMatch(line);
      final checklist = RegExp(
        r'^(\s*)[-*+]\s+\[([ xX])\]\s+(.*)$',
      ).firstMatch(line);
      final bullet = RegExp(r'^(\s*)[-*+]\s+(.*)$').firstMatch(line);
      final numbered = RegExp(r'^(\s*)(\d+[.)])\s+(.*)$').firstMatch(line);
      final quote = RegExp(r'^\s*>\s?(.*)$').firstMatch(line);
      final textStyle = heading == null
          ? const pw.TextStyle(fontSize: 11, lineSpacing: 3)
          : pw.TextStyle(
              fontSize: switch (heading[1]!.length) {
                1 => 20,
                2 => 17,
                3 => 14,
                _ => 12,
              },
              fontWeight: pw.FontWeight.bold,
            );
      final String text;
      String prefix = '';
      if (heading != null) {
        text = heading[2]!;
      } else if (checklist != null) {
        prefix = checklist[2]!.trim().isEmpty ? '[ ] ' : '[x] ';
        text = checklist[3]!;
      } else if (bullet != null) {
        prefix = '• ';
        text = bullet[2]!;
      } else if (numbered != null) {
        prefix = '${numbered[2]} ';
        text = numbered[3]!;
      } else if (quote != null) {
        prefix = '│ ';
        text = quote[1]!;
      } else {
        text = line;
      }
      widgets.add(
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 4),
          child: pw.RichText(
            text: pw.TextSpan(
              text: prefix,
              style: textStyle,
              children: _inlineSpans(text, textStyle),
            ),
          ),
        ),
      );
    }
    if (inCode && codeLines.isNotEmpty) {
      widgets.add(
        pw.Text(codeLines.join('\n'), style: const pw.TextStyle(fontSize: 9)),
      );
    }
    return widgets;
  }

  static List<pw.TextSpan> _inlineSpans(String text, pw.TextStyle baseStyle) {
    final pattern = RegExp(
      r'\*\*(.+?)\*\*|__(.+?)__|\*(.+?)\*|_(.+?)_|`([^`]+)`|==([\s\S]+?)==|\[([^\]]+)\]\(([^)]+)\)',
    );
    final spans = <pw.TextSpan>[];
    var cursor = 0;
    for (final match in pattern.allMatches(text)) {
      if (match.start > cursor) {
        spans.add(
          pw.TextSpan(
            text: text.substring(cursor, match.start),
            style: baseStyle,
          ),
        );
      }
      final bold = match[1] ?? match[2];
      final italic = match[3] ?? match[4];
      if (bold != null) {
        spans.add(
          pw.TextSpan(
            text: bold,
            style: baseStyle.copyWith(fontWeight: pw.FontWeight.bold),
          ),
        );
      } else if (italic != null) {
        spans.add(
          pw.TextSpan(
            text: italic,
            style: baseStyle.copyWith(fontStyle: pw.FontStyle.italic),
          ),
        );
      } else if (match[5] != null) {
        spans.add(
          pw.TextSpan(
            text: match[5],
            style: baseStyle.copyWith(
              font: pw.Font.courier(),
              background: const pw.BoxDecoration(color: PdfColors.grey200),
            ),
          ),
        );
      } else if (match[6] != null) {
        spans.add(
          pw.TextSpan(
            text: match[6],
            style: baseStyle.copyWith(
              background: const pw.BoxDecoration(color: PdfColors.yellow),
            ),
          ),
        );
      } else {
        spans.add(
          pw.TextSpan(
            text: match[7],
            style: baseStyle.copyWith(color: PdfColors.blue),
          ),
        );
      }
      cursor = match.end;
    }
    if (cursor < text.length) {
      spans.add(pw.TextSpan(text: text.substring(cursor), style: baseStyle));
    }
    return spans;
  }
}
