import 'package:flutter/material.dart';

/// Toggles an inline Markdown marker (e.g. `**` for bold, `*` for italic,
/// `~~` for strike-through, `==` for highlight) around the current selection.
///
/// - With no selection the marker pair is inserted and the caret is placed
///   between the two markers, so the next typed characters become formatted.
/// - With a selection the selected text is wrapped.
/// - If the selection is already wrapped the markers are removed again, so the
///   same button toggles formatting on and off.
void applyInlineMarkdown(TextEditingController controller, String marker) {
  final text = controller.text;
  final selection = controller.selection;
  if (!selection.isValid) return;

  final start = selection.start.clamp(0, text.length);
  final end = selection.end.clamp(0, text.length);
  final markerLength = marker.length;

  // No selection: insert an empty marker pair and place the caret inside.
  if (selection.isCollapsed) {
    final newText = text.replaceRange(start, start, '$marker$marker');
    controller.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: start + markerLength),
    );
    return;
  }

  final selected = text.substring(start, end);

  // Markers are part of the selection: remove them.
  if (selected.length >= markerLength * 2 &&
      selected.startsWith(marker) &&
      selected.endsWith(marker)) {
    final inner = selected.substring(markerLength, selected.length - markerLength);
    controller.value = TextEditingValue(
      text: text.replaceRange(start, end, inner),
      selection: TextSelection(
        baseOffset: start,
        extentOffset: start + inner.length,
      ),
    );
    return;
  }

  // Markers sit just outside the selection: remove them.
  final before = start >= markerLength
      ? text.substring(start - markerLength, start)
      : '';
  final after = end + markerLength <= text.length
      ? text.substring(end, end + markerLength)
      : '';
  if (before == marker && after == marker) {
    final newText = text
        .replaceRange(end, end + markerLength, '')
        .replaceRange(start - markerLength, start, '');
    controller.value = TextEditingValue(
      text: newText,
      selection: TextSelection(
        baseOffset: start - markerLength,
        extentOffset: end - markerLength,
      ),
    );
    return;
  }

  // Otherwise wrap the selection.
  controller.value = TextEditingValue(
    text: text.replaceRange(start, end, '$marker$selected$marker'),
    selection: TextSelection(
      baseOffset: start + markerLength,
      extentOffset: end + markerLength,
    ),
  );
}

/// A [TextEditingController] that renders inline Markdown formatting while the
/// user types, so bold / italic / strike-through / highlight are visible in the
/// editor itself (not only in the preview). The underlying text is untouched —
/// only the rendered spans change — so cursor offsets stay correct.
class MarkdownEditingController extends TextEditingController {
  MarkdownEditingController({super.text});

  static final RegExp _pattern = RegExp(
    r'==([^\n]+?)==|\*\*([^\n]+?)\*\*|~~([^\n]+?)~~|\*([^\n*]+?)\*|_([^\n_]+?)_',
  );

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    // While an IME composition is active, let Flutter render the composing
    // underline itself.
    if (withComposing && !value.composing.isCollapsed) {
      return super.buildTextSpan(
        context: context,
        style: style,
        withComposing: withComposing,
      );
    }

    final baseStyle = style ?? const TextStyle();
    final theme = Theme.of(context);
    final text = value.text;
    final spans = <InlineSpan>[];
    var cursor = 0;

    for (final match in _pattern.allMatches(text)) {
      if (match.start > cursor) {
        spans.add(TextSpan(text: text.substring(cursor, match.start)));
      }

      TextStyle? spanStyle;
      if (match.group(1) != null) {
        spanStyle = baseStyle.copyWith(
          backgroundColor: theme.colorScheme.secondaryContainer,
          color: theme.colorScheme.onSecondaryContainer,
          fontWeight: FontWeight.w600,
        );
      } else if (match.group(2) != null) {
        spanStyle = baseStyle.copyWith(fontWeight: FontWeight.bold);
      } else if (match.group(3) != null) {
        spanStyle = baseStyle.copyWith(
          decoration: TextDecoration.lineThrough,
          decorationColor: theme.hintColor,
        );
      } else if (match.group(4) != null || match.group(5) != null) {
        spanStyle = baseStyle.copyWith(fontStyle: FontStyle.italic);
      }

      spans.add(TextSpan(text: match.group(0), style: spanStyle));
      cursor = match.end;
    }

    if (cursor < text.length) {
      spans.add(TextSpan(text: text.substring(cursor)));
    }

    return TextSpan(style: baseStyle, children: spans);
  }
}
