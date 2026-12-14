import 'package:flutter/material.dart';

import '../../core/utils/markdown_format.dart';
import '../../core/utils/markdown_highlight.dart';

typedef InlineFormatCallback = bool Function(String marker);

class EditorToolbar extends StatelessWidget {
  final TextEditingController controller;
  final VoidCallback onStateChanged;
  final bool isPreviewMode;
  final VoidCallback onTogglePreview;
  final bool isBlockMode;
  final VoidCallback? onToggleBlockMode;

  final VoidCallback? onInsertCodeBlock;
  final VoidCallback? onInsertTodo;
  final void Function(int level)? onInsertHeading;
  final VoidCallback? onInsertQuote;
  final VoidCallback? onInsertBullet;
  final VoidCallback? onInsertNumbered;
  final VoidCallback? onInsertDivider;
  final VoidCallback? onInsertTable;
  final VoidCallback? onHighlightSelection;

  /// Called for every inline formatting action (`**` bold, `*` italic,
  /// `~~` strike, `==` highlight, `<u>` underline). In block mode it formats
  /// the focused block and returns `true`; returning `false` (or leaving it
  /// null) falls back to wrapping the selection in [controller].
  final InlineFormatCallback? onInlineFormat;

  const EditorToolbar({
    super.key,
    required this.controller,
    required this.onStateChanged,
    required this.isPreviewMode,
    required this.onTogglePreview,
    this.isBlockMode = true,
    this.onToggleBlockMode,
    this.onInsertCodeBlock,
    this.onInsertTodo,
    this.onInsertHeading,
    this.onInsertQuote,
    this.onInsertBullet,
    this.onInsertNumbered,
    this.onInsertDivider,
    this.onInsertTable,
    this.onHighlightSelection,
    this.onInlineFormat,
  });

  void _wrapSelection(String prefix, [String? suffix]) {
    final s = suffix ?? prefix;
    final text = controller.text;
    final selection = controller.selection;

    if (!selection.isValid || selection.isCollapsed) {
      final cursor = selection.isValid ? selection.baseOffset : text.length;
      final newText = text.replaceRange(cursor, cursor, '$prefix$s');
      controller.value = TextEditingValue(
        text: newText,
        selection: TextSelection.collapsed(offset: cursor + prefix.length),
      );
    } else {
      final selectedText = selection.textInside(text);
      final newText = text.replaceRange(
        selection.start,
        selection.end,
        '$prefix$selectedText$s',
      );
      controller.value = TextEditingValue(
        text: newText,
        selection: TextSelection(
          baseOffset: selection.start + prefix.length,
          extentOffset: selection.end + prefix.length,
        ),
      );
    }
    onStateChanged();
  }

  /// Applies an inline marker to the active block (block mode) or to the
  /// markdown text field (markdown mode).
  void _formatInline(String marker) {
    if (isBlockMode && onInlineFormat != null && onInlineFormat!(marker)) {
      return;
    }
    applyInlineMarkdown(controller, marker);
    onStateChanged();
  }

  void _insertAtLineStart(String marker) {
    final text = controller.text;
    final selection = controller.selection;
    final cursor = selection.isValid ? selection.baseOffset : text.length;

    // Find the start of the current line
    final lineStart = text.lastIndexOf('\n', cursor == 0 ? 0 : cursor - 1) + 1;
    final newText = text.replaceRange(lineStart, lineStart, marker);

    controller.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: cursor + marker.length),
    );
    onStateChanged();
  }

  void _insertSnippet(String snippet) {
    final text = controller.text;
    final selection = controller.selection;
    final cursor = selection.isValid ? selection.baseOffset : text.length;

    final newText = text.replaceRange(cursor, cursor, snippet);
    controller.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: cursor + snippet.length),
    );
    onStateChanged();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      height: 46,
      decoration: BoxDecoration(
        color: theme.cardColor,
        border: Border(bottom: BorderSide(color: theme.dividerColor)),
      ),
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        children: [
          // Block / Markdown mode switch
          if (onToggleBlockMode != null) ...[
            Center(
              child: ActionChip(
                avatar: Icon(
                  isBlockMode ? Icons.view_agenda_rounded : Icons.code_rounded,
                  size: 14,
                  color: theme.primaryColor,
                ),
                label: Text(
                  isBlockMode ? 'Blocks' : 'Markdown',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: theme.primaryColor,
                  ),
                ),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                padding: EdgeInsets.zero,
                tooltip: isBlockMode
                    ? 'Switch to Raw Markdown'
                    : 'Switch to Block Editor',
                onPressed: onToggleBlockMode,
              ),
            ),
            _buildDivider(theme),
          ],

          // Headings
          _ToolbarButton(
            tooltip: 'Heading 1',
            icon: Icons.title_rounded,
            onPressed: () {
              if (isBlockMode && onInsertHeading != null) {
                onInsertHeading!(1);
              } else {
                _insertAtLineStart('# ');
              }
            },
          ),
          _ToolbarButton(
            tooltip: 'Heading 2',
            icon: Icons.format_size_rounded,
            onPressed: () {
              if (isBlockMode && onInsertHeading != null) {
                onInsertHeading!(2);
              } else {
                _insertAtLineStart('## ');
              }
            },
          ),
          _ToolbarButton(
            tooltip: 'Heading 3',
            icon: Icons.text_fields_rounded,
            onPressed: () {
              if (isBlockMode && onInsertHeading != null) {
                onInsertHeading!(3);
              } else {
                _insertAtLineStart('### ');
              }
            },
          ),
          _buildDivider(theme),

          // Inline text formatting — works on selected text in both modes.
          _ToolbarButton(
            tooltip: 'Bold (Ctrl+B)',
            icon: Icons.format_bold_rounded,
            onPressed: () => _formatInline('**'),
          ),
          _ToolbarButton(
            tooltip: 'Italic (Ctrl+I)',
            icon: Icons.format_italic_rounded,
            onPressed: () => _formatInline('*'),
          ),
          _ToolbarButton(
            tooltip: 'Underline (Ctrl+U)',
            icon: Icons.format_underline_rounded,
            onPressed: () => _formatInline('<u>'),
          ),
          _ToolbarButton(
            tooltip: 'Strikethrough',
            icon: Icons.format_strikethrough_rounded,
            onPressed: () => _formatInline('~~'),
          ),
          _ToolbarButton(
            tooltip: 'Highlight selected text',
            icon: Icons.highlight_rounded,
            onPressed: () {
              if (isBlockMode &&
                  onHighlightSelection != null) {
                onHighlightSelection!();
              } else {
                applyMarkdownHighlight(controller);
                onStateChanged();
              }
            },
          ),
          _buildDivider(theme),

          // To-Do Checklist Item with Radio Button
          _ToolbarButton(
            tooltip: 'To-Do Radio Checklist',
            icon: Icons.check_circle_outline_rounded,
            onPressed: () {
              if (isBlockMode && onInsertTodo != null) {
                onInsertTodo!();
              } else {
                _insertAtLineStart('- [ ] ');
              }
            },
          ),

          // Bullet List
          _ToolbarButton(
            tooltip: 'Bullet List',
            icon: Icons.format_list_bulleted_rounded,
            onPressed: () {
              if (isBlockMode && onInsertBullet != null) {
                onInsertBullet!();
              } else {
                _insertAtLineStart('- ');
              }
            },
          ),

          // Numbered List
          _ToolbarButton(
            tooltip: 'Numbered List',
            icon: Icons.format_list_numbered_rounded,
            onPressed: () {
              if (isBlockMode && onInsertNumbered != null) {
                onInsertNumbered!();
              } else {
                _insertAtLineStart('1. ');
              }
            },
          ),
          _buildDivider(theme),

          // Code Block Container
          _ToolbarButton(
            tooltip: 'Code Block',
            icon: Icons.code_rounded,
            onPressed: () {
              if (isBlockMode && onInsertCodeBlock != null) {
                onInsertCodeBlock!();
              } else {
                _wrapSelection('```dart\n', '\n```');
              }
            },
          ),

          _ToolbarButton(
            tooltip: 'Insert table',
            icon: Icons.table_chart_outlined,
            onPressed: () {
              if (isBlockMode && onInsertTable != null) {
                onInsertTable!();
              } else {
                _insertSnippet(
                  '\n| Column 1 | Column 2 |\n| --- | --- |\n|  |  |\n',
                );
              }
            },
          ),

          // Blockquote
          _ToolbarButton(
            tooltip: 'Blockquote',
            icon: Icons.format_quote_rounded,
            onPressed: () {
              if (isBlockMode && onInsertQuote != null) {
                onInsertQuote!();
              } else {
                _insertAtLineStart('> ');
              }
            },
          ),

          // Horizontal Divider
          _ToolbarButton(
            tooltip: 'Divider',
            icon: Icons.horizontal_rule_rounded,
            onPressed: () {
              if (isBlockMode && onInsertDivider != null) {
                onInsertDivider!();
              } else {
                _insertSnippet('\n\n---\n\n');
              }
            },
          ),

          // Link
          _ToolbarButton(
            tooltip: 'Insert Link',
            icon: Icons.link_rounded,
            onPressed: () => _wrapSelection('[', '](https://)'),
          ),

          _buildDivider(theme),

          // Preview Toggle Button
          IconButton(
            tooltip: isPreviewMode ? 'Switch to Edit' : 'Preview Note',
            icon: Icon(
              isPreviewMode
                  ? Icons.edit_note_rounded
                  : Icons.visibility_outlined,
              color: isPreviewMode ? theme.primaryColor : null,
              size: 20,
            ),
            visualDensity: VisualDensity.compact,
            onPressed: onTogglePreview,
          ),
        ],
      ),
    );
  }

  Widget _buildDivider(ThemeData theme) {
    return Container(
      width: 1,
      height: 22,
      margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
      color: theme.dividerColor,
    );
  }
}

class _ToolbarButton extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;

  const _ToolbarButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: IconButton(
        icon: Icon(icon, size: 19),
        onPressed: onPressed,
        visualDensity: VisualDensity.compact,
        constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
        padding: const EdgeInsets.all(6),
      ),
    );
  }
}
