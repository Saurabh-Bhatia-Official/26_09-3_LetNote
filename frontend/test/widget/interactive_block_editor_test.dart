import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:let_note/presentation/widgets/interactive_block_editor.dart';

Future<void> _pumpEditor(
  WidgetTester tester,
  String markdown,
  List<String> changes,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: InteractiveBlockEditor(
          initialMarkdown: markdown,
          onContentChanged: changes.add,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('table cells and row controls persist as Markdown', (
    tester,
  ) async {
    final changes = <String>[];
    await _pumpEditor(
      tester,
      '| Name | Value |\n| --- | --- |\n| A | 1 |',
      changes,
    );

    await tester.tap(find.text('A'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'B');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(changes.last, contains('| B | 1 |'));
    expect(find.text('Add row'), findsOneWidget);
    await tester.tap(find.text('Add row'));
    await tester.pumpAndSettle();
    expect(changes.last, contains('|  |  |'));
  });

  testWidgets('slash command turns a paragraph into an editable table', (
    tester,
  ) async {
    final changes = <String>[];
    await _pumpEditor(tester, '', changes);

    await tester.enterText(find.byType(TextField).first, '/table');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(find.text('Add column'), findsOneWidget);
    expect(changes.last, contains('| Column 1 | Column 2 |'));
  });

  testWidgets('nested checklist items can be outdented', (tester) async {
    final changes = <String>[];
    await _pumpEditor(tester, '- [ ] Parent\n  - [ ] Child', changes);

    await tester.tap(find.byTooltip('Outdent checklist item'));
    await tester.pumpAndSettle();

    expect(changes.last, contains('- [ ] Parent\n- [ ] Child'));
  });
}
