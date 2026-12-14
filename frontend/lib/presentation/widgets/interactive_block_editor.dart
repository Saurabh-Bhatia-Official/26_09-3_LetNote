import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';
import '../../core/utils/markdown_format.dart';
import '../../core/utils/markdown_highlight.dart';

enum BlockType {
  heading1,
  heading2,
  heading3,
  paragraph,
  todo,
  code,
  quote,
  bullet,
  numbered,
  divider,
  table,
}

class NoteBlock {
  final String id;
  BlockType type;
  String content;
  bool isChecked;
  int indent;
  String language;
  int? number;

  NoteBlock({
    required this.id,
    required this.type,
    required this.content,
    this.isChecked = false,
    this.indent = 0,
    this.language = 'dart',
    this.number,
  });

  NoteBlock copyWith({
    BlockType? type,
    String? content,
    bool? isChecked,
    int? indent,
    String? language,
    int? number,
  }) {
    return NoteBlock(
      id: id,
      type: type ?? this.type,
      content: content ?? this.content,
      isChecked: isChecked ?? this.isChecked,
      indent: indent ?? this.indent,
      language: language ?? this.language,
      number: number ?? this.number,
    );
  }
}

class InteractiveBlockEditor extends StatefulWidget {
  final String initialMarkdown;
  final ValueChanged<String> onContentChanged;

  const InteractiveBlockEditor({
    super.key,
    required this.initialMarkdown,
    required this.onContentChanged,
  });

  @override
  State<InteractiveBlockEditor> createState() => InteractiveBlockEditorState();
}

class InteractiveBlockEditorState extends State<InteractiveBlockEditor> {
  final _uuid = const Uuid();
  List<NoteBlock> _blocks = [];
  final Map<String, TextEditingController> _controllers = {};
  final Map<String, FocusNode> _focusNodes = {};
  String? _activeBlockId;
  bool _isInternalChange = false;

  static const List<String> supportedLanguages = [
    'dart',
    'javascript',
    'typescript',
    'python',
    'html',
    'css',
    'json',
    'sql',
    'bash',
    'rust',
    'go',
    'cpp',
    'markdown',
    'plaintext',
  ];

  @override
  void initState() {
    super.initState();
    _parseMarkdownToBlocks(widget.initialMarkdown);
  }

  @override
  void didUpdateWidget(covariant InteractiveBlockEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isInternalChange &&
        oldWidget.initialMarkdown != widget.initialMarkdown) {
      _parseMarkdownToBlocks(widget.initialMarkdown);
    }
    _isInternalChange = false;
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    for (final focusNode in _focusNodes.values) {
      focusNode.dispose();
    }
    super.dispose();
  }

  TextEditingController _getController(NoteBlock block) {
    if (!_controllers.containsKey(block.id)) {
      final controller = TextEditingController(text: block.content);
      controller.addListener(() {
        if (block.content != controller.text) {
          block.content = controller.text;
          _notifyMarkdownChanged();
        }
      });
      _controllers[block.id] = controller;
    }
    return _controllers[block.id]!;
  }

  FocusNode _getFocusNode(NoteBlock block) {
    return _focusNodes.putIfAbsent(block.id, () {
      final focusNode = FocusNode(
        onKeyEvent: (node, event) {
          if (event is KeyDownEvent &&
              event.logicalKey == LogicalKeyboardKey.enter &&
              block.type == BlockType.paragraph &&
              _consumeSlashCommand(block, _controllers[block.id]?.text ?? '')) {
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
      );
      focusNode.addListener(() {
        if (focusNode.hasFocus) _activeBlockId = block.id;
      });
      return focusNode;
    });
  }

  /// Wraps the selected text in the active block with the Markdown highlight.
  void highlightSelection() {
    _applyInlineFormat('==');
  }

  /// Applies an inline format marker (`**` bold, `*` italic, `~~` strike,
  /// `==` highlight, `<u>` underline) to the current selection of the block
  /// that currently has focus.
  void _applyInlineFormat(String marker) {
    final blockId = _activeBlockId;
    final controller = blockId == null ? null : _controllers[blockId];
    if (controller == null) return;
    if (!controller.selection.isValid) {
      controller.selection = TextSelection.collapsed(
        offset: controller.text.length,
      );
    }
    applyInlineMarkdown(controller, marker);
    _notifyMarkdownChanged();
  }

  /// Applies a formatting marker to the currently focused block. Returns
  /// `false` when no block is focused so the caller can fall back.
  bool formatSelection(String marker) {
    final blockId = _activeBlockId;
    final controller = blockId == null ? null : _controllers[blockId];
    if (controller == null) return false;
    _applyInlineFormat(marker);
    return true;
  }

  void _parseMarkdownToBlocks(String markdown) {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    _controllers.clear();
    for (final focusNode in _focusNodes.values) {
      focusNode.dispose();
    }
    _focusNodes.clear();
    _activeBlockId = null;

    final lines = markdown.split('\n');
    final parsed = <NoteBlock>[];

    int i = 0;
    while (i < lines.length) {
      final line = lines[i];
      final trimmed = line.trim();

      // Code Block Detection: ```[lang] ... ```
      if (trimmed.startsWith('```')) {
        final lang = trimmed.substring(3).trim();
        final codeLines = <String>[];
        i++;
        while (i < lines.length && !lines[i].trim().startsWith('```')) {
          codeLines.add(lines[i]);
          i++;
        }
        // consume closing ```
        if (i < lines.length && lines[i].trim().startsWith('```')) {
          i++;
        }
        parsed.add(
          NoteBlock(
            id: _uuid.v4(),
            type: BlockType.code,
            content: codeLines.join('\n'),
            language: lang.isEmpty ? 'dart' : lang.toLowerCase(),
          ),
        );
        continue;
      }

      // Checklist / Todo Detection: - [ ] or - [x] or [ ] or [x]
      if (trimmed.contains('|') &&
          i + 1 < lines.length &&
          _isTableSeparator(lines[i + 1])) {
        final rows = <List<String>>[_parseTableRow(line)];
        i += 2;
        while (i < lines.length && lines[i].trim().contains('|')) {
          rows.add(_parseTableRow(lines[i]));
          i++;
        }
        parsed.add(
          NoteBlock(
            id: _uuid.v4(),
            type: BlockType.table,
            content: jsonEncode(rows),
          ),
        );
        continue;
      }

      final todoMatch = RegExp(
        r'^(?:-\s+)?\[([ xX])\]\s*(.*)$',
      ).firstMatch(trimmed);
      if (todoMatch != null) {
        final isChecked = todoMatch.group(1)!.trim().toLowerCase() == 'x';
        final content = todoMatch.group(2) ?? '';
        parsed.add(
          NoteBlock(
            id: _uuid.v4(),
            type: BlockType.todo,
            content: content,
            isChecked: isChecked,
            indent:
                (RegExp(r'^\s*').firstMatch(line)?.group(0)?.length ?? 0) ~/ 2,
          ),
        );
        i++;
        continue;
      }

      // Headings
      if (trimmed.startsWith('### ')) {
        parsed.add(
          NoteBlock(
            id: _uuid.v4(),
            type: BlockType.heading3,
            content: trimmed.substring(4),
          ),
        );
        i++;
        continue;
      } else if (trimmed.startsWith('## ')) {
        parsed.add(
          NoteBlock(
            id: _uuid.v4(),
            type: BlockType.heading2,
            content: trimmed.substring(3),
          ),
        );
        i++;
        continue;
      } else if (trimmed.startsWith('# ')) {
        parsed.add(
          NoteBlock(
            id: _uuid.v4(),
            type: BlockType.heading1,
            content: trimmed.substring(2),
          ),
        );
        i++;
        continue;
      }

      // Blockquotes
      if (trimmed.startsWith('> ')) {
        parsed.add(
          NoteBlock(
            id: _uuid.v4(),
            type: BlockType.quote,
            content: trimmed.substring(2),
          ),
        );
        i++;
        continue;
      }

      // Divider
      if (trimmed == '---' || trimmed == '***' || trimmed == '___') {
        parsed.add(
          NoteBlock(id: _uuid.v4(), type: BlockType.divider, content: ''),
        );
        i++;
        continue;
      }

      // Numbered list
      final numMatch = RegExp(r'^(\d+)\.\s+(.*)$').firstMatch(trimmed);
      if (numMatch != null) {
        final num = int.tryParse(numMatch.group(1)!) ?? 1;
        final content = numMatch.group(2) ?? '';
        parsed.add(
          NoteBlock(
            id: _uuid.v4(),
            type: BlockType.numbered,
            content: content,
            number: num,
          ),
        );
        i++;
        continue;
      }

      // Bullet list
      if (trimmed.startsWith('- ') || trimmed.startsWith('* ')) {
        parsed.add(
          NoteBlock(
            id: _uuid.v4(),
            type: BlockType.bullet,
            content: trimmed.substring(2),
          ),
        );
        i++;
        continue;
      }

      // Default paragraph (ignore purely blank lines unless whole note is empty)
      if (trimmed.isNotEmpty || parsed.isEmpty) {
        parsed.add(
          NoteBlock(id: _uuid.v4(), type: BlockType.paragraph, content: line),
        );
      }
      i++;
    }

    if (parsed.isEmpty) {
      parsed.add(
        NoteBlock(id: _uuid.v4(), type: BlockType.paragraph, content: ''),
      );
    }

    setState(() {
      _blocks = parsed;
    });
  }

  bool _isTableSeparator(String line) {
    final cells = line.trim().replaceAll(RegExp(r'^\||\|$'), '').split('|');
    return cells.isNotEmpty &&
        cells.every((cell) => RegExp(r'^\s*:?-{3,}:?\s*$').hasMatch(cell));
  }

  List<String> _parseTableRow(String line) => line
      .trim()
      .replaceAll(RegExp(r'^\||\|$'), '')
      .split(RegExp(r'(?<!\\)\|'))
      .map(
        (cell) => cell.trim().replaceAll(r'\|', '|').replaceAll('<br>', '\n'),
      )
      .toList();

  List<List<String>> _tableRows(NoteBlock block) {
    try {
      final rows = (jsonDecode(block.content) as List)
          .map((row) => (row as List).map((cell) => '$cell').toList())
          .toList();
      if (rows.isNotEmpty) {
        final columnCount = rows.fold<int>(
          0,
          (count, row) => row.length > count ? row.length : count,
        );
        if (columnCount > 0) {
          return rows
              .map(
                (row) => List<String>.generate(
                  columnCount,
                  (column) => column < row.length ? row[column] : '',
                ),
              )
              .toList();
        }
      }
    } catch (_) {}
    return [
      ['Column 1', 'Column 2'],
      ['', ''],
    ];
  }

  String _blocksToMarkdown() {
    final buffer = StringBuffer();
    for (int i = 0; i < _blocks.length; i++) {
      final block = _blocks[i];
      switch (block.type) {
        case BlockType.heading1:
          buffer.writeln('# ${block.content}');
          buffer.writeln();
          break;
        case BlockType.heading2:
          buffer.writeln('## ${block.content}');
          buffer.writeln();
          break;
        case BlockType.heading3:
          buffer.writeln('### ${block.content}');
          buffer.writeln();
          break;
        case BlockType.todo:
          buffer.writeln(
            '${'  ' * block.indent}- [${block.isChecked ? 'x' : ' '}] ${block.content}',
          );
          break;
        case BlockType.code:
          buffer.writeln('```${block.language}');
          buffer.writeln(block.content);
          buffer.writeln('```');
          buffer.writeln();
          break;
        case BlockType.quote:
          buffer.writeln('> ${block.content}');
          buffer.writeln();
          break;
        case BlockType.bullet:
          buffer.writeln('- ${block.content}');
          break;
        case BlockType.numbered:
          buffer.writeln('${block.number ?? (i + 1)}. ${block.content}');
          break;
        case BlockType.divider:
          buffer.writeln('---');
          buffer.writeln();
          break;
        case BlockType.paragraph:
          buffer.writeln(block.content);
          buffer.writeln();
          break;
        case BlockType.table:
          final rows = _tableRows(block);
          final columns = rows
              .map((row) => row.length)
              .reduce((a, b) => a > b ? a : b);
          String formatRow(List<String> row) =>
              '| ${List.generate(columns, (column) => (column < row.length ? row[column] : '').replaceAll('|', r'\|').replaceAll('\n', '<br>')).join(' | ')} |';
          buffer.writeln(formatRow(rows.first));
          buffer.writeln('| ${List.filled(columns, '---').join(' | ')} |');
          for (final row in rows.skip(1)) {
            buffer.writeln(formatRow(row));
          }
          buffer.writeln();
          break;
      }
    }
    return buffer.toString().trimRight();
  }

  void _notifyMarkdownChanged() {
    _isInternalChange = true;
    final markdown = _blocksToMarkdown();
    widget.onContentChanged(markdown);
  }

  // Public methods called by toolbar
  void insertCodeBlock([String language = 'dart']) {
    setState(() {
      final newBlock = NoteBlock(
        id: _uuid.v4(),
        type: BlockType.code,
        content: '',
        language: language,
      );
      _blocks.add(newBlock);
    });
    _notifyMarkdownChanged();
  }

  void insertTodoItem() {
    setState(() {
      final newBlock = NoteBlock(
        id: _uuid.v4(),
        type: BlockType.todo,
        content: '',
        isChecked: false,
      );
      _blocks.add(newBlock);
    });
    _notifyMarkdownChanged();
  }

  void insertHeading(int level) {
    setState(() {
      final type = level == 1
          ? BlockType.heading1
          : level == 2
          ? BlockType.heading2
          : BlockType.heading3;
      final newBlock = NoteBlock(id: _uuid.v4(), type: type, content: '');
      _blocks.add(newBlock);
    });
    _notifyMarkdownChanged();
  }

  void insertQuote() {
    setState(() {
      final newBlock = NoteBlock(
        id: _uuid.v4(),
        type: BlockType.quote,
        content: '',
      );
      _blocks.add(newBlock);
    });
    _notifyMarkdownChanged();
  }

  void insertBulletItem() {
    setState(() {
      final newBlock = NoteBlock(
        id: _uuid.v4(),
        type: BlockType.bullet,
        content: '',
      );
      _blocks.add(newBlock);
    });
    _notifyMarkdownChanged();
  }

  void insertNumberedItem() {
    setState(() {
      final count =
          _blocks.where((b) => b.type == BlockType.numbered).length + 1;
      final newBlock = NoteBlock(
        id: _uuid.v4(),
        type: BlockType.numbered,
        content: '',
        number: count,
      );
      _blocks.add(newBlock);
    });
    _notifyMarkdownChanged();
  }

  void insertDivider() {
    setState(() {
      final newBlock = NoteBlock(
        id: _uuid.v4(),
        type: BlockType.divider,
        content: '',
      );
      _blocks.add(newBlock);
    });
    _notifyMarkdownChanged();
  }

  void insertParagraph() {
    setState(() {
      final newBlock = NoteBlock(
        id: _uuid.v4(),
        type: BlockType.paragraph,
        content: '',
      );
      _blocks.add(newBlock);
    });
    _notifyMarkdownChanged();
  }

  void insertTable() {
    setState(() {
      _blocks.add(
        NoteBlock(
          id: _uuid.v4(),
          type: BlockType.table,
          content: jsonEncode([
            ['Column 1', 'Column 2'],
            ['', ''],
          ]),
        ),
      );
    });
    _notifyMarkdownChanged();
  }

  bool _consumeSlashCommand(NoteBlock block, String input) {
    final command = input.trim().toLowerCase();
    final commands = <String, BlockType>{
      '/h1': BlockType.heading1,
      '/heading1': BlockType.heading1,
      '/h2': BlockType.heading2,
      '/heading': BlockType.heading2,
      '/heading2': BlockType.heading2,
      '/h3': BlockType.heading3,
      '/heading3': BlockType.heading3,
      '/todo': BlockType.todo,
      '/checklist': BlockType.todo,
      '/text': BlockType.paragraph,
      '/paragraph': BlockType.paragraph,
      '/bullet': BlockType.bullet,
      '/list': BlockType.bullet,
      '/bullet-list': BlockType.bullet,
      '/unordered-list': BlockType.bullet,
      '/ordered': BlockType.numbered,
      '/ol': BlockType.numbered,
      '/ordered-list': BlockType.numbered,
      '/number': BlockType.numbered,
      '/numbered-list': BlockType.numbered,
      '/quote': BlockType.quote,
      '/blockquote': BlockType.quote,
      '/code': BlockType.code,
      '/code-block': BlockType.code,
      '/divider': BlockType.divider,
      '/horizontal-rule': BlockType.divider,
      '/table': BlockType.table,
    };
    final type = commands[command];
    if (type == null) return false;
    setState(() {
      block.type = type;
      block.content = type == BlockType.table
          ? jsonEncode([
              ['Column 1', 'Column 2'],
              ['', ''],
            ])
          : '';
      block.isChecked = false;
      block.language = 'dart';
      if (type == BlockType.numbered) block.number = 1;
      _controllers[block.id]?.clear();
    });
    _notifyMarkdownChanged();
    return true;
  }

  Future<void> _editTableCell(
    NoteBlock block,
    List<List<String>> rows,
    int row,
    int column,
  ) async {
    final value = await showDialog<String>(
      context: context,
      builder: (_) => _TableCellEditDialog(
        initialValue: rows[row][column],
        title: row == 0 ? 'Edit column name' : 'Edit cell',
      ),
    );
    if (value == null) return;
    rows[row][column] = value;
    block.content = jsonEncode(rows);
    _notifyMarkdownChanged();
    if (mounted) setState(() {});
  }

  void _addTableRow(NoteBlock block) {
    final rows = _tableRows(block);
    rows.add(List.filled(rows.first.length, ''));
    block.content = jsonEncode(rows);
    setState(() {});
    _notifyMarkdownChanged();
  }

  void _removeTableRow(NoteBlock block, int index) {
    final rows = _tableRows(block);
    if (rows.length <= 1 || index == 0) return;
    rows.removeAt(index);
    block.content = jsonEncode(rows);
    setState(() {});
    _notifyMarkdownChanged();
  }

  void _addTableColumn(NoteBlock block) {
    final rows = _tableRows(block);
    for (var index = 0; index < rows.length; index++) {
      rows[index].add(index == 0 ? 'Column ${rows.first.length + 1}' : '');
    }
    block.content = jsonEncode(rows);
    setState(() {});
    _notifyMarkdownChanged();
  }

  void _removeTableColumn(NoteBlock block, int column) {
    final rows = _tableRows(block);
    if (rows.first.length <= 1) return;
    for (final row in rows) {
      row.removeAt(column);
    }
    block.content = jsonEncode(rows);
    setState(() {});
    _notifyMarkdownChanged();
  }

  void _removeBlock(int index) {
    if (index >= 0 && index < _blocks.length) {
      setState(() {
        final removed = _blocks.removeAt(index);
        _controllers.remove(removed.id)?.dispose();
        _focusNodes.remove(removed.id)?.dispose();
        if (_blocks.isEmpty) {
          _blocks.add(
            NoteBlock(id: _uuid.v4(), type: BlockType.paragraph, content: ''),
          );
        }
      });
      _notifyMarkdownChanged();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ReorderableListView.builder(
      padding: const EdgeInsets.only(bottom: 60),
      itemCount: _blocks.length + 1,
      buildDefaultDragHandles: false,
      onReorderItem: (oldIndex, newIndex) {
        if (oldIndex == _blocks.length) {
          return;
        }
        if (newIndex < 0 ||
            newIndex >= _blocks.length ||
            newIndex == oldIndex) {
          return;
        }
        setState(() {
          final block = _blocks.removeAt(oldIndex);
          _blocks.insert(newIndex, block);
        });
        _notifyMarkdownChanged();
      },
      itemBuilder: (context, index) {
        if (index == _blocks.length) {
          return Container(
            key: const ValueKey('block-quick-add'),
            child: _buildQuickAddBar(theme),
          );
        }
        final block = _blocks[index];
        return ReorderableDelayedDragStartListener(
          key: ValueKey(block.id),
          index: index,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 24,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Icon(
                      Icons.drag_indicator,
                      size: 18,
                      color: theme.hintColor.withValues(alpha: .45),
                    ),
                  ),
                ),
                Expanded(child: _buildBlockWidget(theme, block, index)),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildBlockWidget(ThemeData theme, NoteBlock block, int index) {
    switch (block.type) {
      case BlockType.todo:
        return _buildTodoWidget(theme, block, index);
      case BlockType.code:
        return _buildCodeBlockWidget(theme, block, index);
      case BlockType.heading1:
        return _buildHeadingWidget(
          theme,
          block,
          index,
          24,
          FontWeight.bold,
          theme.primaryColor,
        );
      case BlockType.heading2:
        return _buildHeadingWidget(
          theme,
          block,
          index,
          20,
          FontWeight.bold,
          null,
        );
      case BlockType.heading3:
        return _buildHeadingWidget(
          theme,
          block,
          index,
          17,
          FontWeight.w600,
          null,
        );
      case BlockType.quote:
        return _buildQuoteWidget(theme, block, index);
      case BlockType.bullet:
        return _buildBulletWidget(theme, block, index);
      case BlockType.numbered:
        return _buildNumberedWidget(theme, block, index);
      case BlockType.divider:
        return _buildDividerWidget(theme, block, index);
      case BlockType.paragraph:
        return _buildParagraphWidget(theme, block, index);
      case BlockType.table:
        return _buildTableWidget(theme, block);
    }
  }

  Widget _buildTableWidget(ThemeData theme, NoteBlock block) {
    final rows = _tableRows(block);
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowColor: WidgetStatePropertyAll(
                theme.colorScheme.primaryContainer.withValues(alpha: 0.65),
              ),
              headingTextStyle: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.onPrimaryContainer,
                fontWeight: FontWeight.bold,
              ),
              dataTextStyle: theme.textTheme.bodyMedium,
              dividerThickness: 0.8,
              columns: [
                for (var column = 0; column < rows.first.length; column++)
                  DataColumn(
                    label: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextButton(
                          onPressed: () =>
                              _editTableCell(block, rows, 0, column),
                          child: _buildTableCellText(
                            rows.first[column].isEmpty
                                ? 'Column ${column + 1}'
                                : rows.first[column],
                            theme,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Delete column',
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.close, size: 16),
                          onPressed: () => _removeTableColumn(block, column),
                        ),
                      ],
                    ),
                  ),
                const DataColumn(label: Text('')),
              ],
              rows: [
                for (var row = 1; row < rows.length; row++)
                  DataRow(
                    cells: [
                      for (var column = 0; column < rows.first.length; column++)
                        DataCell(
                          InkWell(
                            onTap: () =>
                                _editTableCell(block, rows, row, column),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(
                                minWidth: 96,
                                minHeight: 32,
                              ),
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: _buildTableCellText(
                                  rows[row][column].isEmpty
                                      ? 'Tap to edit'
                                      : rows[row][column],
                                  theme,
                                  isPlaceholder: rows[row][column].isEmpty,
                                ),
                              ),
                            ),
                          ),
                        ),
                      DataCell(
                        IconButton(
                          tooltip: 'Delete row',
                          icon: const Icon(Icons.delete_outline, size: 18),
                          onPressed: () => _removeTableRow(block, row),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Wrap(
              spacing: 8,
              children: [
                TextButton.icon(
                  onPressed: () => _addTableRow(block),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add row'),
                ),
                TextButton.icon(
                  onPressed: () => _addTableColumn(block),
                  icon: const Icon(Icons.view_column_outlined, size: 18),
                  label: const Text('Add column'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTableCellText(
    String value,
    ThemeData theme, {
    bool isPlaceholder = false,
  }) {
    final spans = <TextSpan>[];
    final pattern = RegExp(r'==([\s\S]+?)==');
    var cursor = 0;
    for (final match in pattern.allMatches(value)) {
      if (match.start > cursor) {
        spans.add(TextSpan(text: value.substring(cursor, match.start)));
      }
      spans.add(
        TextSpan(
          text: match[1],
          style: TextStyle(
            backgroundColor: theme.colorScheme.secondaryContainer,
            color: theme.colorScheme.onSecondaryContainer,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
      cursor = match.end;
    }
    if (cursor < value.length) {
      spans.add(TextSpan(text: value.substring(cursor)));
    }
    return Text.rich(
      TextSpan(
        style: isPlaceholder
            ? TextStyle(color: theme.hintColor)
            : theme.textTheme.bodyMedium,
        children: spans,
      ),
      softWrap: true,
    );
  }

  // 1. To-Do Checklist Widget with Interactive Radio Button
  Widget _buildTodoWidget(ThemeData theme, NoteBlock block, int index) {
    final controller = _getController(block);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      decoration: BoxDecoration(
        color: block.isChecked
            ? theme.dividerColor.withValues(alpha: 0.1)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Interactive Radio Button for Checklist
          InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () {
              setState(() {
                block.isChecked = !block.isChecked;
              });
              _notifyMarkdownChanged();
            },
            child: Padding(
              padding: const EdgeInsets.all(6.0),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: block.isChecked
                      ? theme.primaryColor
                      : Colors.transparent,
                  border: Border.all(
                    color: block.isChecked
                        ? theme.primaryColor
                        : theme.hintColor.withValues(alpha: 0.7),
                    width: 2,
                  ),
                ),
                child: block.isChecked
                    ? const Icon(
                        Icons.check_rounded,
                        size: 14,
                        color: Colors.white,
                      )
                    : null,
              ),
            ),
          ),
          const SizedBox(width: 8),

          // Editable task text
          Expanded(
            child: TextField(
              controller: controller,
              focusNode: _getFocusNode(block),
              style: TextStyle(
                fontSize: 15,
                decoration: block.isChecked ? TextDecoration.lineThrough : null,
                decorationColor: theme.hintColor,
                color: block.isChecked ? theme.hintColor : null,
              ),
              decoration: InputDecoration(
                hintText: 'To-do item...',
                hintStyle: TextStyle(
                  color: theme.hintColor.withValues(alpha: 0.6),
                ),
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 8),
              ),
              onSubmitted: (_) => insertTodoItem(),
            ),
          ),

          if (block.indent > 0)
            IconButton(
              tooltip: 'Outdent checklist item',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.format_indent_decrease, size: 18),
              onPressed: () {
                setState(() => block.indent--);
                _notifyMarkdownChanged();
              },
            ),
          IconButton(
            tooltip: 'Indent checklist item',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.format_indent_increase, size: 18),
            onPressed: () {
              setState(() => block.indent = (block.indent + 1).clamp(0, 8));
              _notifyMarkdownChanged();
            },
          ),

          // Delete todo button
          IconButton(
            icon: Icon(
              Icons.close_rounded,
              size: 16,
              color: theme.hintColor.withValues(alpha: 0.5),
            ),
            tooltip: 'Delete Item',
            visualDensity: VisualDensity.compact,
            onPressed: () => _removeBlock(index),
          ),
        ],
      ),
    );
  }

  // 2. Dedicated Code Block Container Widget
  Widget _buildCodeBlockWidget(ThemeData theme, NoteBlock block, int index) {
    final controller = _getController(block);
    const codeBg = Color(0xFF1E1E2E);
    const codeHeaderBg = Color(0xFF181825);
    const codeTextColor = Color(0xFFCDD6F4);

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: codeBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF313244)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Code Block Header Bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: const BoxDecoration(
              color: codeHeaderBg,
              borderRadius: BorderRadius.vertical(top: Radius.circular(11)),
              border: Border(bottom: BorderSide(color: Color(0xFF313244))),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.terminal_rounded,
                  size: 16,
                  color: Color(0xFFCBA6F7),
                ),
                const SizedBox(width: 8),
                // Language Dropdown
                PopupMenuButton<String>(
                  tooltip: 'Change Language',
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF313244),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          block.language.toUpperCase(),
                          style: const TextStyle(
                            color: Color(0xFF89B4FA),
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.8,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.arrow_drop_down_rounded,
                          size: 14,
                          color: Color(0xFF89B4FA),
                        ),
                      ],
                    ),
                  ),
                  itemBuilder: (ctx) => supportedLanguages.map((lang) {
                    return PopupMenuItem(
                      value: lang,
                      child: Text(
                        lang.toUpperCase(),
                        style: const TextStyle(fontSize: 12),
                      ),
                    );
                  }).toList(),
                  onSelected: (selectedLang) {
                    setState(() {
                      block.language = selectedLang;
                    });
                    _notifyMarkdownChanged();
                  },
                ),
                const Spacer(),
                // Copy Code Button
                IconButton(
                  icon: const Icon(
                    Icons.copy_rounded,
                    size: 16,
                    color: Color(0xFFA6ADC8),
                  ),
                  tooltip: 'Copy Code',
                  visualDensity: VisualDensity.compact,
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: controller.text));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Row(
                          children: const [
                            Icon(
                              Icons.check_circle_rounded,
                              color: Colors.greenAccent,
                              size: 18,
                            ),
                            SizedBox(width: 8),
                            Text('Code copied to clipboard!'),
                          ],
                        ),
                        duration: const Duration(seconds: 2),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  },
                ),
                // Remove Code Block Button
                IconButton(
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    size: 16,
                    color: Color(0xFFF38BA8),
                  ),
                  tooltip: 'Delete Code Block',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _removeBlock(index),
                ),
              ],
            ),
          ),

          // Code Text Area
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: controller,
              focusNode: _getFocusNode(block),
              maxLines: null,
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 13.5,
                color: codeTextColor,
                height: 1.5,
              ),
              decoration: const InputDecoration(
                hintText: '// Write your code snippet here...',
                hintStyle: TextStyle(
                  color: Color(0xFF6C7086),
                  fontFamily: 'monospace',
                ),
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // 3. Heading Widget (H1, H2, H3)
  Widget _buildHeadingWidget(
    ThemeData theme,
    NoteBlock block,
    int index,
    double fontSize,
    FontWeight fontWeight,
    Color? color,
  ) {
    final controller = _getController(block);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: TextField(
            controller: controller,
            focusNode: _getFocusNode(block),
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: fontWeight,
              color: color ?? theme.textTheme.titleLarge?.color,
            ),
            decoration: InputDecoration(
              hintText: 'Heading...',
              hintStyle: TextStyle(
                color: theme.hintColor.withValues(alpha: 0.5),
              ),
              border: InputBorder.none,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(vertical: 6),
            ),
          ),
        ),
        IconButton(
          icon: Icon(
            Icons.close_rounded,
            size: 16,
            color: theme.hintColor.withValues(alpha: 0.4),
          ),
          visualDensity: VisualDensity.compact,
          onPressed: () => _removeBlock(index),
        ),
      ],
    );
  }

  // 4. Blockquote Widget
  Widget _buildQuoteWidget(ThemeData theme, NoteBlock block, int index) {
    final controller = _getController(block);

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: theme.primaryColor.withValues(alpha: 0.06),
        borderRadius: const BorderRadius.horizontal(right: Radius.circular(8)),
        border: Border(left: BorderSide(color: theme.primaryColor, width: 4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.format_quote_rounded,
            size: 20,
            color: theme.primaryColor.withValues(alpha: 0.6),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: controller,
              focusNode: _getFocusNode(block),
              maxLines: null,
              style: TextStyle(
                fontStyle: FontStyle.italic,
                fontSize: 15,
                color: theme.textTheme.bodyMedium?.color,
              ),
              decoration: const InputDecoration(
                hintText: 'Quote text...',
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          IconButton(
            icon: Icon(
              Icons.close_rounded,
              size: 16,
              color: theme.hintColor.withValues(alpha: 0.4),
            ),
            visualDensity: VisualDensity.compact,
            onPressed: () => _removeBlock(index),
          ),
        ],
      ),
    );
  }

  // 5. Bullet List Widget
  Widget _buildBulletWidget(ThemeData theme, NoteBlock block, int index) {
    final controller = _getController(block);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8.0),
          child: Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: theme.primaryColor,
            ),
          ),
        ),
        Expanded(
          child: TextField(
            controller: controller,
            focusNode: _getFocusNode(block),
            style: const TextStyle(fontSize: 15),
            decoration: const InputDecoration(
              hintText: 'List item...',
              border: InputBorder.none,
              isDense: true,
              contentPadding: EdgeInsets.symmetric(vertical: 6),
            ),
            onSubmitted: (_) => insertBulletItem(),
          ),
        ),
        IconButton(
          icon: Icon(
            Icons.close_rounded,
            size: 16,
            color: theme.hintColor.withValues(alpha: 0.4),
          ),
          visualDensity: VisualDensity.compact,
          onPressed: () => _removeBlock(index),
        ),
      ],
    );
  }

  // 6. Numbered List Widget
  Widget _buildNumberedWidget(ThemeData theme, NoteBlock block, int index) {
    final controller = _getController(block);
    final numStr = '${block.number ?? (index + 1)}.';

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6.0),
          child: Text(
            numStr,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: theme.primaryColor,
              fontSize: 14,
            ),
          ),
        ),
        Expanded(
          child: TextField(
            controller: controller,
            focusNode: _getFocusNode(block),
            style: const TextStyle(fontSize: 15),
            decoration: const InputDecoration(
              hintText: 'Numbered item...',
              border: InputBorder.none,
              isDense: true,
              contentPadding: EdgeInsets.symmetric(vertical: 6),
            ),
            onSubmitted: (_) => insertNumberedItem(),
          ),
        ),
        IconButton(
          icon: Icon(
            Icons.close_rounded,
            size: 16,
            color: theme.hintColor.withValues(alpha: 0.4),
          ),
          visualDensity: VisualDensity.compact,
          onPressed: () => _removeBlock(index),
        ),
      ],
    );
  }

  // 7. Divider Widget
  Widget _buildDividerWidget(ThemeData theme, NoteBlock block, int index) {
    return Row(
      children: [
        Expanded(child: Divider(color: theme.dividerColor, thickness: 1.5)),
        IconButton(
          icon: Icon(
            Icons.close_rounded,
            size: 16,
            color: theme.hintColor.withValues(alpha: 0.4),
          ),
          visualDensity: VisualDensity.compact,
          onPressed: () => _removeBlock(index),
        ),
      ],
    );
  }

  // 8. Paragraph Widget
  Widget _buildParagraphWidget(ThemeData theme, NoteBlock block, int index) {
    final controller = _getController(block);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: TextField(
            controller: controller,
            focusNode: _getFocusNode(block),
            maxLines: null,
            style: const TextStyle(fontSize: 15, height: 1.5),
            decoration: InputDecoration(
              hintText: index == 0
                  ? 'Start writing... (/h1, /list, /table, /code)'
                  : 'Type a slash command: /h1, /list, /table, /code',
              hintStyle: TextStyle(
                color: theme.hintColor.withValues(alpha: 0.5),
              ),
              border: InputBorder.none,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(vertical: 6),
            ),
            textInputAction: TextInputAction.done,
            onSubmitted: (value) => _consumeSlashCommand(block, value),
          ),
        ),
        if (_blocks.length > 1)
          IconButton(
            icon: Icon(
              Icons.close_rounded,
              size: 16,
              color: theme.hintColor.withValues(alpha: 0.3),
            ),
            visualDensity: VisualDensity.compact,
            onPressed: () => _removeBlock(index),
          ),
      ],
    );
  }

  // Quick Block Add Bar at the bottom
  Widget _buildQuickAddBar(ThemeData theme) {
    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: theme.dividerColor.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            'Add Block:',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: theme.hintColor,
            ),
          ),
          _QuickAddChip(
            icon: Icons.check_circle_outline_rounded,
            label: 'To-Do Radio',
            onTap: insertTodoItem,
          ),
          _QuickAddChip(
            icon: Icons.code_rounded,
            label: 'Code Block',
            onTap: () => insertCodeBlock('dart'),
          ),
          _QuickAddChip(
            icon: Icons.title_rounded,
            label: 'Heading',
            onTap: () => insertHeading(2),
          ),
          _QuickAddChip(
            icon: Icons.format_quote_rounded,
            label: 'Quote',
            onTap: insertQuote,
          ),
          _QuickAddChip(
            icon: Icons.format_list_bulleted_rounded,
            label: 'Bullet',
            onTap: insertBulletItem,
          ),
          _QuickAddChip(
            icon: Icons.text_fields_rounded,
            label: 'Text',
            onTap: insertParagraph,
          ),
          _QuickAddChip(
            icon: Icons.table_chart_outlined,
            label: 'Table',
            onTap: insertTable,
          ),
        ],
      ),
    );
  }
}

class _TableCellEditDialog extends StatefulWidget {
  const _TableCellEditDialog({required this.initialValue, required this.title});

  final String initialValue;
  final String title;

  @override
  State<_TableCellEditDialog> createState() => _TableCellEditDialogState();
}

class _TableCellEditDialogState extends State<_TableCellEditDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      controller: _controller,
      autofocus: true,
      textInputAction: TextInputAction.done,
      onSubmitted: (value) => Navigator.pop(context, value),
      decoration: const InputDecoration(
        labelText: 'Value',
        helperText: 'Press Enter to save',
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      TextButton.icon(
        onPressed: () => applyMarkdownHighlight(_controller),
        icon: const Icon(Icons.highlight_rounded, size: 18),
        label: const Text('Highlight'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _controller.text),
        child: const Text('Save'),
      ),
    ],
  );
}

class _QuickAddChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _QuickAddChip({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ActionChip(
      avatar: Icon(icon, size: 14, color: theme.primaryColor),
      label: Text(label, style: const TextStyle(fontSize: 12)),
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      onPressed: onTap,
    );
  }
}
