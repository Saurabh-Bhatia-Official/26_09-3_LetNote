import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:markdown/markdown.dart' as md;

import 'markdown_format.dart';

/// Highlights the current selection with `==...==`.
void applyMarkdownHighlight(TextEditingController controller) {
  applyInlineMarkdown(controller, '==');
}

/// Inline Markdown syntax for `<u>underlined text</u>`.
class MarkdownUnderlineSyntax extends md.InlineSyntax {
  MarkdownUnderlineSyntax() : super(r'<u>([\s\S]+?)</u>');

  @override
  bool onMatch(md.InlineParser parser, Match match) {
    parser.addNode(md.Element.text('u', match[1]!));
    return true;
  }
}

class MarkdownUnderlineBuilder extends MarkdownElementBuilder {
  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    return Text(
      element.textContent,
      style: (parentStyle ?? DefaultTextStyle.of(context).style).merge(
        const TextStyle(decoration: TextDecoration.underline),
      ),
    );
  }
}

/// Inline Markdown syntax for `==highlighted text==`.
class MarkdownHighlightSyntax extends md.InlineSyntax {
  MarkdownHighlightSyntax() : super(r'==([\s\S]+?)==');

  @override
  bool onMatch(md.InlineParser parser, Match match) {
    parser.addNode(md.Element.text('mark', match[1]!));
    return true;
  }
}

class MarkdownHighlightBuilder extends MarkdownElementBuilder {
  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final theme = Theme.of(context);
    final highlightStyle = TextStyle(
      color: theme.colorScheme.onSecondaryContainer,
      backgroundColor: theme.colorScheme.secondaryContainer,
      fontWeight: FontWeight.w600,
    );
    return Text(
      element.textContent,
      style: (parentStyle ?? DefaultTextStyle.of(context).style).merge(
        highlightStyle,
      ),
    );
  }
}
