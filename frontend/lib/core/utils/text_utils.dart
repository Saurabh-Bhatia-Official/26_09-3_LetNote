import 'package:flutter/material.dart';

class TextUtils {
  /// Calculate word count of a string
  static int countWords(String text) {
    if (text.trim().isEmpty) return 0;
    final words = text.trim().split(RegExp(r'\s+'));
    return words.length;
  }

  /// Calculate character count excluding whitespace
  static int countCharacters(String text, {bool includeWhitespace = true}) {
    if (includeWhitespace) {
      return text.length;
    }
    return text.replaceAll(RegExp(r'\s'), '').length;
  }

  /// Strip markdown and formatting symbols for clean plain text preview and FTS5 indexing
  static String stripMarkdown(String markdown) =>
      _stripMarkdown(markdown, preserveHighlights: false);

  static String _stripMarkdown(
    String markdown, {
    required bool preserveHighlights,
  }) {
    var plain = markdown;
    // Remove headers
    plain = plain.replaceAll(RegExp(r'^#{1,6}\s+', multiLine: true), '');
    // Remove bold/italic (handling ***, **, *, ___, __, _)
    if (!preserveHighlights) {
      plain = plain.replaceAllMapped(RegExp(r'==([\s\S]+?)=='), (m) => m[1]!);
    }
    plain = plain.replaceAllMapped(
      RegExp(r'\*\*\*([^*]+?)\*\*\*'),
      (m) => m[1]!,
    );
    plain = plain.replaceAllMapped(RegExp(r'___([^_]+?)___'), (m) => m[1]!);
    plain = plain.replaceAllMapped(RegExp(r'\*\*([^*]+?)\*\*'), (m) => m[1]!);
    plain = plain.replaceAllMapped(RegExp(r'__([^_]+?)__'), (m) => m[1]!);
    plain = plain.replaceAllMapped(RegExp(r'\*([^*]+?)\*'), (m) => m[1]!);
    plain = plain.replaceAllMapped(RegExp(r'_([^_]+?)_'), (m) => m[1]!);
    // Remove inline code
    plain = plain.replaceAllMapped(RegExp(r'`([^`]+)`'), (m) => m[1]!);
    // Remove code blocks
    plain = plain.replaceAll(RegExp(r'```[\s\S]*?```'), ' ');
    // Remove blockquotes
    plain = plain.replaceAll(RegExp(r'^>\s+', multiLine: true), '');
    // Remove checklists
    plain = plain.replaceAll(
      RegExp(r'^-\s+\[[\sxX]\]\s+', multiLine: true),
      '',
    );
    // Remove list markers
    plain = plain.replaceAll(RegExp(r'^[\*\-\+]\s+', multiLine: true), '');
    plain = plain.replaceAll(RegExp(r'^\d+\.\s+', multiLine: true), '');
    // Remove links [text](url) -> text
    plain = plain.replaceAllMapped(
      RegExp(r'\[([^\]]+)\]\([^\)]+\)'),
      (m) => m[1]!,
    );
    return plain.trim();
  }

  /// Builds inline spans so saved highlights remain visible in app previews.
  static TextSpan markdownPreviewSpan(
    String markdown, {
    TextStyle? style,
    Color highlightBackground = const Color(0xFFFFE082),
    Color? highlightForeground,
  }) {
    final segments = _highlightSegments(markdown);
    return TextSpan(
      style: style,
      children: [
        for (final segment in segments)
          TextSpan(
            text: segment.text,
            style: segment.isHighlighted
                ? (style ?? const TextStyle()).copyWith(
                    backgroundColor: highlightBackground,
                    color: highlightForeground,
                    fontWeight: FontWeight.w600,
                  )
                : null,
          ),
      ],
    );
  }

  /// Builds a search snippet while preserving marked text in its context.
  static TextSpan createSnippetSpan(
    String content,
    String query, {
    int snippetLength = 120,
    TextStyle? style,
    Color highlightBackground = const Color(0xFFFFE082),
    Color? highlightForeground,
  }) {
    final segments = _highlightSegments(content);
    final plainText = segments.map((segment) => segment.text).join();
    if (plainText.isEmpty) return const TextSpan(text: '');

    var start = 0;
    var end = plainText.length.clamp(0, snippetLength);
    if (query.trim().isNotEmpty) {
      final matchIndex = plainText.toLowerCase().indexOf(query.toLowerCase());
      if (matchIndex >= 0) {
        start = (matchIndex - 40).clamp(0, plainText.length);
        end = (matchIndex + query.length + 80).clamp(0, plainText.length);
      }
    }

    final spans = <InlineSpan>[];
    if (start > 0) spans.add(const TextSpan(text: '...'));
    var offset = 0;
    for (final segment in segments) {
      final segmentEnd = offset + segment.text.length;
      final overlapStart = start > offset ? start : offset;
      final overlapEnd = end < segmentEnd ? end : segmentEnd;
      if (overlapStart < overlapEnd) {
        spans.add(
          TextSpan(
            text: plainText.substring(overlapStart, overlapEnd),
            style: segment.isHighlighted
                ? (style ?? const TextStyle()).copyWith(
                    backgroundColor: highlightBackground,
                    color: highlightForeground,
                    fontWeight: FontWeight.w600,
                  )
                : null,
          ),
        );
      }
      offset = segmentEnd;
    }
    if (end < plainText.length) spans.add(const TextSpan(text: '...'));
    return TextSpan(style: style, children: spans);
  }

  static List<_MarkdownTextSegment> _highlightSegments(String markdown) {
    final text = _stripMarkdown(markdown, preserveHighlights: true);
    final segments = <_MarkdownTextSegment>[];
    final pattern = RegExp(r'==([\s\S]+?)==');
    var cursor = 0;
    for (final match in pattern.allMatches(text)) {
      if (match.start > cursor) {
        segments.add(
          _MarkdownTextSegment(text.substring(cursor, match.start), false),
        );
      }
      segments.add(_MarkdownTextSegment(match[1]!, true));
      cursor = match.end;
    }
    if (cursor < text.length) {
      segments.add(_MarkdownTextSegment(text.substring(cursor), false));
    }
    if (segments.isEmpty) segments.add(_MarkdownTextSegment(text, false));
    return segments;
  }

  /// Extract auto-title from the first non-empty line of content
  static String extractTitleFromContent(
    String content, [
    String defaultTitle = 'Untitled Note',
  ]) {
    final lines = content.trim().split('\n');
    for (var line in lines) {
      final stripped = stripMarkdown(line).trim();
      if (stripped.isNotEmpty) {
        if (stripped.length > 60) {
          return '${stripped.substring(0, 57)}...';
        }
        return stripped;
      }
    }
    return defaultTitle;
  }

  /// Generate highlighted preview snippet around matching search terms
  static String createSnippet(
    String content,
    String query, {
    int snippetLength = 120,
  }) {
    final plainContent = stripMarkdown(content);
    if (query.trim().isEmpty || plainContent.isEmpty) {
      final preview = plainContent;
      return preview.length > snippetLength
          ? '${preview.substring(0, snippetLength)}...'
          : preview;
    }

    final lowerContent = plainContent.toLowerCase();
    final lowerQuery = query.toLowerCase();
    final index = lowerContent.indexOf(lowerQuery);

    if (index == -1) {
      return plainContent.length > snippetLength
          ? '${plainContent.substring(0, snippetLength)}...'
          : plainContent;
    }

    final start = (index - 40).clamp(0, plainContent.length);
    final end = (index + query.length + 80).clamp(0, plainContent.length);

    var snippet = plainContent.substring(start, end).replaceAll('\n', ' ');
    if (start > 0) snippet = '...$snippet';
    if (end < plainContent.length) snippet = '$snippet...';

    return snippet;
  }
}

class _MarkdownTextSegment {
  const _MarkdownTextSegment(this.text, this.isHighlighted);

  final String text;
  final bool isHighlighted;
}
