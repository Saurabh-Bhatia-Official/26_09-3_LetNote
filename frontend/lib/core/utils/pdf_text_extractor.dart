import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart' show ZLibDecoder;

/// Minimal, dependency-free text extraction for text-based PDF documents.
///
/// Reads page content streams, walks the text operators (`Tj`, `TJ`, `'`, `"`)
/// and decodes the font encodings referenced by the page. It intentionally does
/// not render pages or perform OCR: scanned, image-only PDFs yield no text and
/// the caller reports that to the user.
///
/// This exists so PDF import works on every Flutter target (including web and
/// Windows) without a native PDFium binary or C toolchain.
class PdfTextExtractor {
  PdfTextExtractor._();

  static String extract(Uint8List bytes) {
    final latin = latin1.decode(bytes, allowInvalid: true);
    if (!latin.startsWith('%PDF')) {
      throw const FormatException('The file is not a valid PDF document.');
    }
    if (latin.contains('/Encrypt')) {
      throw const FormatException(
        'Password-protected PDFs are not supported. Remove the password and try again.',
      );
    }
    final document = _PdfParser(bytes).parse();

    final pages = <String>[];
    for (final page in document.pages) {
      final fonts = document.fontsFor(page);
      final output = StringBuffer();
      for (final stream in document.contentStreams(page)) {
        _ContentStreamReader(stream, fonts, output).read();
      }
      final text = _tidy(output.toString());
      if (text.isNotEmpty) pages.add(text);
    }
    return pages.join('\n\n');
  }

  static String _tidy(String text) => text
      .replaceAll(RegExp(r'[ \t]+\n'), '\n')
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();
}

class _PdfDocument {
  _PdfDocument(this._objects, this._trailer);

  final Map<int, Object?> _objects;
  final Map<String, Object?> _trailer;

  Map<String, Object?>? get _catalog {
    final root = resolve(_trailer['Root']);
    if (root is _PdfStream) return root.dict;
    return root is Map<String, Object?> ? root : null;
  }

  List<Map<String, Object?>> get pages {
    final catalog = _catalog;
    if (catalog == null) return const [];
    final result = <Map<String, Object?>>[];
    _collectPages(catalog['Pages'], result, <_PdfRef>{});
    return result;
  }

  void _collectPages(
    Object? node,
    List<Map<String, Object?>> out,
    Set<_PdfRef> seen,
  ) {
    if (node is _PdfRef && !seen.add(node)) return;
    final map = _asDictionary(resolve(node));
    if (map == null) return;
    final kids = map['Kids'];
    if (map['Type'] == '/Pages' || (map['Type'] == null && kids is List)) {
      final resolvedKids = resolve(kids);
      if (resolvedKids is List) {
        for (final kid in resolvedKids) {
          _collectPages(kid, out, seen);
        }
        return;
      }
    }
    out.add(map);
  }

  Map<String, Object?>? _asDictionary(Object? value) {
    if (value is _PdfStream) return value.dict;
    return value is Map<String, Object?> ? value : null;
  }

  Object? resolve(Object? value) {
    var current = value;
    var depth = 0;
    while (current is _PdfRef && depth++ < 32) {
      current = _objects[current.number];
    }
    return current;
  }

  Iterable<Uint8List> contentStreams(Map<String, Object?> page) sync* {
    final contents = resolve(page['Contents']);
    final parts = contents is List ? contents : <Object?>[?contents];
    for (final part in parts) {
      final stream = resolve(part);
      if (stream is _PdfStream) {
        final data = stream.decode();
        if (data.isNotEmpty) yield data;
      }
    }
  }

  Map<String, _PdfFont> fontsFor(Map<String, Object?> page) {
    final fonts = <String, _PdfFont>{};
    Object? resources = page['Resources'];
    var depth = 0;
    while (resources == null && depth++ < 32) {
      final parent = _asDictionary(resolve(page['Parent']));
      if (parent == null) break;
      page = parent;
      resources = page['Resources'];
    }
    final resourceDict = _asDictionary(resolve(resources));
    if (resourceDict == null) return fonts;
    final fontDict = _asDictionary(resolve(resourceDict['Font']));
    if (fontDict == null) return fonts;
    for (final entry in fontDict.entries) {
      final font = _asDictionary(resolve(entry.value));
      if (font != null) fonts['/${entry.key}'] = _PdfFont(this, font);
    }
    return fonts;
  }
}

class _PdfStream {
  _PdfStream(this.dict, this.raw);

  final Map<String, Object?> dict;
  final Uint8List raw;

  List<String> get _filters {
    final filter = dict['Filter'];
    if (filter is String) return [filter];
    if (filter is List) return filter.whereType<String>().toList();
    return const [];
  }

  Uint8List decode() {
    var data = raw;
    for (final filter in _filters) {
      if (filter != '/FlateDecode' && filter != '/Fl') {
        // Image codecs (DCT, JBIG2, ...) carry no text operands.
        return Uint8List(0);
      }
      try {
        data = ZLibDecoder().decodeBytes(data);
      } on Object {
        return Uint8List(0);
      }
    }
    return data;
  }
}

class _PdfRef {
  const _PdfRef(this.number);
  final int number;
  @override
  bool operator ==(Object other) => other is _PdfRef && other.number == number;
  @override
  int get hashCode => number.hashCode;
}

class _PdfParser {
  _PdfParser(this.bytes) : _text = latin1.decode(bytes, allowInvalid: true);

  final Uint8List bytes;
  final String _text;
  final Map<int, Object?> _objects = {};
  final Map<int, int> _offsets = {};
  final Map<int, Map<int, int>> _compressed = {};
  final Map<String, Object?> _trailer = {};

  _PdfDocument parse() {
    var offset = _lastXrefOffset();
    final visited = <int>{};
    while (offset != null && offset >= 0 && visited.add(offset)) {
      final trailer = _readXrefSection(offset);
      for (final entry in trailer.entries) {
        _trailer.putIfAbsent(entry.key, () => entry.value);
      }
      offset = _previousXref(offset);
    }

    _expandObjectStreams();

    if (_trailer['Root'] == null) {
      // Damaged or unusual cross-reference data: recover by scanning objects.
      _scanObjects();
      for (final match in RegExp(r'trailer').allMatches(_text)) {
        final parsed = _TokenReader(_text, match.end).parseObject();
        if (parsed is Map<String, Object?>) {
          for (final entry in parsed.entries) {
            _trailer.putIfAbsent(entry.key, () => entry.value);
          }
        }
      }
    }

    if (_trailer['Encrypt'] != null) {
      throw const FormatException(
        'Password-protected PDFs are not supported. Remove the password and try again.',
      );
    }
    return _PdfDocument(_objects, _trailer);
  }

  int? _lastXrefOffset() {
    final start = _text.lastIndexOf('startxref');
    if (start < 0) return null;
    final match = RegExp(
      r'startxref\s+(\d+)',
    ).firstMatch(_text.substring(start));
    return match == null ? null : int.tryParse(match.group(1)!);
  }

  int? _previousXref(int offset) {
    final end = (offset + 2048).clamp(0, _text.length);
    final match = RegExp(
      r'/Prev\s+(\d+)',
    ).firstMatch(_text.substring(offset, end));
    return match == null ? null : int.tryParse(match.group(1)!);
  }

  Map<String, Object?> _readXrefSection(int offset) {
    if (offset < 0 || offset >= _text.length) return {};
    final reader = _TokenReader(_text, offset);
    if (reader.peekKeyword('xref')) {
      return _readXrefTable(reader);
    }
    final object = _parseIndirectObjectAt(offset);
    final stream = object?.$2;
    if (stream != null && stream.dict['Type'] == '/XRef') {
      _readXrefStream(stream);
      return stream.dict;
    }
    return {};
  }

  Map<String, Object?> _readXrefTable(_TokenReader reader) {
    reader.consumeKeyword('xref');
    while (true) {
      reader.skipWhitespace();
      if (reader.isDone || reader.peekKeyword('trailer')) break;
      final start = reader.parseInt();
      final count = reader.parseInt();
      if (start == null || count == null) return {};
      for (var i = 0; i < count; i++) {
        reader.skipWhitespace();
        final objOffset = reader.parseInt();
        final generation = reader.parseInt();
        reader.skipWhitespace();
        final inUse = reader.nextChar();
        final number = start + i;
        if (objOffset == null || generation == null || inUse != 'n') continue;
        if (_objects.containsKey(number)) continue;
        final parsed = _parseIndirectObjectAt(objOffset);
        if (parsed != null) _objects[number] = parsed.$1;
      }
    }
    reader.consumeKeyword('trailer');
    final parsed = reader.parseObject();
    return parsed is Map<String, Object?> ? parsed : {};
  }

  void _readXrefStream(_PdfStream stream) {
    final widths = _intList(stream.dict['W']);
    if (widths.length < 3) return;
    final size = stream.dict['Size'];
    final index = _intList(stream.dict['Index']);
    final ranges = index.length >= 2 ? index : [0, size is int ? size : 0];
    final data = stream.decode();
    var pos = 0;

    int field(int width) {
      var value = 0;
      for (var i = 0; i < width; i++) {
        if (pos >= data.length) return -1;
        value = (value << 8) | data[pos++];
      }
      return value;
    }

    for (var r = 0; r + 1 < ranges.length; r += 2) {
      for (var i = 0; i < ranges[r + 1]; i++) {
        final type = widths[0] == 0 ? 1 : field(widths[0]);
        final second = field(widths[1]);
        final third = field(widths[2]);
        if (type < 0 || second < 0) return;
        final number = ranges[r] + i;
        if (type == 1 && !_objects.containsKey(number)) {
          final parsed = _parseIndirectObjectAt(second);
          if (parsed != null) _objects[number] = parsed.$1;
        } else if (type == 2) {
          _compressed.putIfAbsent(second, () => {})[number] = third;
        }
      }
    }
  }

  void _expandObjectStreams() {
    if (_compressed.isEmpty) return;
    _compressed.forEach((streamNumber, entries) {
      var stream = _objects[streamNumber];
      stream ??= _parseIndirectObjectAt(_offsets[streamNumber] ?? -1)?.$2;
      if (stream is! _PdfStream) return;
      final data = stream.decode();
      final first = stream.dict['First'];
      final reader = _TokenReader(
        latin1.decode(data, allowInvalid: true),
        first is int ? first : 0,
      );
      final byOffset = <int, Object?>{};
      while (!reader.isDone) {
        byOffset[reader.position] = reader.parseObject();
        reader.skipWhitespace();
      }
      entries.forEach((offset, number) {
        if (_objects[number] == null && byOffset.containsKey(offset)) {
          _objects[number] = byOffset[offset];
        }
      });
    });
  }

  void _scanObjects() {
    for (final match in RegExp(
      r'(?<=\s|^)(\d+)\s+(\d+)\s+obj\b',
    ).allMatches(_text)) {
      final number = int.parse(match.group(1)!);
      if (_objects.containsKey(number)) continue;
      final parsed = _parseIndirectObjectAt(match.start);
      if (parsed != null) _objects[number] = parsed.$1;
    }
  }

  /// Returns the object value and, for streams, the stream object.
  (Object? value, _PdfStream? stream)? _parseIndirectObjectAt(int offset) {
    if (offset < 0 || offset >= _text.length) return null;
    final reader = _TokenReader(_text, offset);
    final number = reader.parseInt();
    final generation = reader.parseInt();
    if (number == null || generation == null || !reader.consumeKeyword('obj')) {
      return null;
    }
    _offsets.putIfAbsent(number, () => offset);
    final dict = reader.parseObject();
    if (dict is! Map<String, Object?>) return (dict, null);
    if (!reader.consumeKeyword('stream')) return (dict, null);
    reader.skipStreamEol();
    final dataStart = reader.position;
    var dataEnd = _text.indexOf('endstream', dataStart);
    if (dataEnd < 0) dataEnd = _text.length;
    while (dataEnd > dataStart &&
        (_text.codeUnitAt(dataEnd - 1) == 0x0A ||
            _text.codeUnitAt(dataEnd - 1) == 0x0D)) {
      dataEnd--;
    }
    final length = dict['Length'];
    if (length is int &&
        length >= 0 &&
        dataStart + length <= dataEnd &&
        _text.substring(dataStart + length, dataEnd + 1).trim().isEmpty) {
      dataEnd = dataStart + length;
    }
    final stream = _PdfStream(
      dict,
      Uint8List.sublistView(bytes, dataStart, dataEnd),
    );
    return (stream, stream);
  }

  static List<int> _intList(Object? value) {
    if (value is! List) return const [];
    return value.whereType<int>().toList();
  }
}

class _PdfFont {
  _PdfFont(this._document, this.dict) : _differences = _loadDifferences(dict);

  final _PdfDocument _document;
  final Map<String, Object?> dict;
  final Map<int, String>? _differences;
  Map<int, String>? _cachedUnicodeMap;

  bool get isComposite => dict['Subtype'] == '/Type0';

  String decodeCode(int code) {
    if (isComposite) {
      final map = _cachedUnicodeMap ??= _loadUnicodeMap();
      return map?[code] ?? '';
    }
    final difference = _differences?[code];
    if (difference != null) return _glyphToUnicode(difference);
    return code <= 0xFF ? String.fromCharCode(code) : '';
  }

  Map<int, String>? _loadUnicodeMap() {
    final toUnicode = _document.resolve(dict['ToUnicode']);
    if (toUnicode is _PdfStream) {
      final data = toUnicode.decode();
      if (data.isNotEmpty) {
        final map = _parseToUnicode(latin1.decode(data, allowInvalid: true));
        if (map.isNotEmpty) return map;
      }
    }
    final encoding = dict['Encoding'];
    if (encoding is String && encoding.contains('Identity')) {
      return {for (var i = 0; i < 0x10000; i++) i: String.fromCharCode(i)};
    }
    return const {};
  }

  static Map<int, String> _parseToUnicode(String content) {
    final result = <int, String>{};
    for (final block in RegExp(
      r'beginbfchar([\s\S]*?)endbfchar',
    ).allMatches(content)) {
      for (final pair in RegExp(
        r'<([0-9A-Fa-f]+)>\s*<([0-9A-Fa-f]+)>',
      ).allMatches(block.group(1)!)) {
        result[int.parse(pair.group(1)!, radix: 16)] = _hexToText(
          pair.group(2)!,
        );
      }
    }
    for (final block in RegExp(
      r'beginbfrange([\s\S]*?)endbfrange',
    ).allMatches(content)) {
      for (final range in RegExp(
        r'<([0-9A-Fa-f]+)>\s*<([0-9A-Fa-f]+)>\s*(<[0-9A-Fa-f]+>|\[[^\]]*\])',
      ).allMatches(block.group(1)!)) {
        final start = int.parse(range.group(1)!, radix: 16);
        final end = int.parse(range.group(2)!, radix: 16);
        final target = range.group(3)!;
        if (target.startsWith('[')) {
          final items = RegExp(r'<([0-9A-Fa-f]+)>').allMatches(target).toList();
          for (var i = 0; i <= end - start && i < items.length; i++) {
            result[start + i] = _hexToText(items[i].group(1)!);
          }
        } else {
          final base = _hexToText(target.substring(1, target.length - 1));
          if (base.isEmpty) continue;
          final baseCode = base.codeUnitAt(0);
          for (var i = 0; i <= end - start; i++) {
            result[start + i] = String.fromCharCode(baseCode + i);
          }
        }
      }
    }
    return result;
  }

  static String _hexToText(String hex) {
    final buffer = StringBuffer();
    for (var i = 0; i + 3 < hex.length; i += 4) {
      buffer.writeCharCode(int.parse(hex.substring(i, i + 4), radix: 16));
    }
    return buffer.toString();
  }

  static Map<int, String>? _loadDifferences(Map<String, Object?> dict) {
    final encoding = dict['Encoding'];
    if (encoding is! Map) return null;
    final differences = encoding['Differences'];
    if (differences is! List) return null;
    final map = <int, String>{};
    var code = 0;
    for (final entry in differences) {
      if (entry is int) {
        code = entry;
      } else if (entry is String && entry.startsWith('/')) {
        map[code++] = entry.substring(1);
      }
    }
    return map;
  }

  static String _glyphToUnicode(String glyph) {
    const specials = {
      'space': ' ',
      'exclam': '!',
      'quotedbl': '"',
      'numbersign': '#',
      'dollar': r'$',
      'percent': '%',
      'ampersand': '&',
      'quotesingle': "'",
      'quoteright': '\u2019',
      'quoteleft': '\u2018',
      'quotedblleft': '\u201C',
      'quotedblright': '\u201D',
      'parenleft': '(',
      'parenright': ')',
      'asterisk': '*',
      'plus': '+',
      'comma': ',',
      'hyphen': '-',
      'period': '.',
      'slash': '/',
      'colon': ':',
      'semicolon': ';',
      'less': '<',
      'equal': '=',
      'greater': '>',
      'question': '?',
      'at': '@',
      'bracketleft': '[',
      'backslash': r'\',
      'bracketright': ']',
      'underscore': '_',
      'braceleft': '{',
      'bar': '|',
      'braceright': '}',
      'endash': '\u2013',
      'emdash': '\u2014',
      'bullet': '\u2022',
      'ellipsis': '\u2026',
      'fi': 'fi',
      'fl': 'fl',
    };
    return specials[glyph] ?? (glyph.length == 1 ? glyph : '');
  }
}

/// Interprets a decoded content stream and appends the text it paints.
class _ContentStreamReader {
  _ContentStreamReader(this.data, this.fonts, this.output);

  final Uint8List data;
  final Map<String, _PdfFont> fonts;
  final StringBuffer output;
  _PdfFont? _font;
  double _lastY = 0;

  void read() {
    final reader = _TokenReader(latin1.decode(data, allowInvalid: true), 0);
    final operands = <Object?>[];
    while (!reader.isDone) {
      final token = reader.parseToken();
      if (token is! _Operator) {
        operands.add(token);
        continue;
      }
      _apply(token.name, operands);
      operands.clear();
    }
  }

  void _apply(String op, List<Object?> operands) {
    switch (op) {
      case 'Tf':
        if (operands.length >= 2 && operands[0] is String) {
          _font = fonts[operands[0] as String];
        }
      case 'Td':
      case 'TD':
        if (operands.length >= 2) {
          final ty = operands[1];
          if (ty is num && ty != 0) _newLine();
        }
      case 'T*':
        _newLine();
      case 'Tm':
        if (operands.length >= 6 && operands[5] is num) {
          final y = (operands[5] as num).toDouble();
          if ((_lastY - y).abs() > 1) {
            _newLine();
          } else if (_needsSpace) {
            output.write(' ');
          }
          _lastY = y;
        }
      case 'Tj':
        _writeText(operands.lastOrNull);
      case "'":
        _newLine();
        _writeText(operands.lastOrNull);
      case '"':
        _newLine();
        _writeText(operands.lastOrNull);
      case 'TJ':
        final array = operands.lastOrNull;
        if (array is List) {
          final buffer = StringBuffer();
          for (final item in array) {
            if (item is String) {
              buffer.write(_decode(item));
            } else if (item is num && -item.toDouble() > 180) {
              buffer.write(' ');
            }
          }
          _append(buffer.toString());
        }
    }
  }

  bool _needsSpace = false;

  void _writeText(Object? value) {
    if (value is String) _append(_decode(value));
  }

  void _append(String text) {
    if (text.isEmpty) return;
    if (_needsSpace) output.write(' ');
    output.write(text);
    _needsSpace = !text.endsWith(' ');
  }

  void _newLine() {
    output.write('\n');
    _needsSpace = false;
  }

  String _decode(String encoded) {
    final font = _font;
    if (font == null) return encoded;
    final buffer = StringBuffer();
    if (font.isComposite) {
      for (var i = 0; i + 1 < encoded.length; i += 2) {
        buffer.write(
          font.decodeCode(
            (encoded.codeUnitAt(i) << 8) | encoded.codeUnitAt(i + 1),
          ),
        );
      }
    } else {
      for (var i = 0; i < encoded.length; i++) {
        buffer.write(font.decodeCode(encoded.codeUnitAt(i)));
      }
    }
    return buffer.toString();
  }
}

class _Operator {
  const _Operator(this.name);
  final String name;
}

/// Minimal PDF lexer and object parser. `parseObject` returns `null`, bool,
/// num, String (names keep their leading `/`), `List`, `Map`, `_PdfRef` or a
/// `_Operator`. `parseToken` additionally reports operators that end objects.
class _TokenReader {
  _TokenReader(this.text, this.position);

  final String text;
  int position;

  bool get isDone => position >= text.length;

  static bool _isWhitespace(int c) =>
      c == 0x20 ||
      c == 0x0A ||
      c == 0x0D ||
      c == 0x09 ||
      c == 0x0C ||
      c == 0x00;

  static bool _isDelimiter(int c) =>
      c == 0x28 || // (
      c == 0x29 || // )
      c == 0x3C || // <
      c == 0x3E || // >
      c == 0x5B || // [
      c == 0x5D || // ]
      c == 0x7B || // {
      c == 0x7D || // }
      c == 0x2F || // /
      c == 0x25; // %

  void skipWhitespace() {
    while (position < text.length) {
      final c = text.codeUnitAt(position);
      if (_isWhitespace(c)) {
        position++;
      } else if (c == 0x25) {
        while (position < text.length &&
            text.codeUnitAt(position) != 0x0A &&
            text.codeUnitAt(position) != 0x0D) {
          position++;
        }
      } else {
        return;
      }
    }
  }

  void skipStreamEol() {
    if (position < text.length && text.codeUnitAt(position) == 0x0D) position++;
    if (position < text.length && text.codeUnitAt(position) == 0x0A) position++;
  }

  int? parseInt() {
    skipWhitespace();
    final start = position;
    while (position < text.length) {
      final c = text.codeUnitAt(position);
      if (c < 0x30 || c > 0x39) break;
      position++;
    }
    if (position == start) return null;
    return int.tryParse(text.substring(start, position));
  }

  /// Returns the next non-whitespace character without consuming it.
  String? peekChar() {
    skipWhitespace();
    if (isDone) return null;
    return String.fromCharCode(text.codeUnitAt(position));
  }

  /// Consumes and returns the next non-whitespace character.
  String? nextChar() {
    final char = peekChar();
    if (char != null) position++;
    return char;
  }

  bool peekKeyword(String keyword) {
    skipWhitespace();
    return _peekKeywordHere(keyword);
  }

  bool _peekKeywordHere(String keyword) {
    if (!text.startsWith(keyword, position)) return false;
    final end = position + keyword.length;
    return end >= text.length ||
        _isWhitespace(text.codeUnitAt(end)) ||
        _isDelimiter(text.codeUnitAt(end));
  }

  bool consumeKeyword(String keyword) {
    skipWhitespace();
    if (!_peekKeywordHere(keyword)) return false;
    position += keyword.length;
    return true;
  }

  Object? parseObject() {
    final token = parseToken();
    if (token is _NumberToken) {
      final saved = position;
      // "12 0 R" is an indirect reference; the generation may be any number.
      final generation = _readUnsignedInt();
      if (generation != null && consumeKeyword('R')) {
        return _PdfRef(token.value.toInt());
      }
      position = saved;
      return token.value;
    }
    return token;
  }

  int? _readUnsignedInt() => parseInt();

  Object? parseToken() {
    skipWhitespace();
    if (isDone) return _Operator('');
    final c = text.codeUnitAt(position);
    if (c == 0x28) return _parseLiteralString();
    if (c == 0x3C) {
      if (position + 1 < text.length && text.codeUnitAt(position + 1) == 0x3C) {
        position += 2;
        return _parseDictionary();
      }
      return _parseHexString();
    }
    if (c == 0x5B) {
      position++;
      final list = <Object?>[];
      while (true) {
        skipWhitespace();
        if (isDone) break;
        if (text.codeUnitAt(position) == 0x5D) {
          position++;
          break;
        }
        list.add(parseObject());
      }
      return list;
    }
    if (c == 0x2F) {
      position++;
      final start = position;
      while (position < text.length &&
          !_isWhitespace(text.codeUnitAt(position)) &&
          !_isDelimiter(text.codeUnitAt(position))) {
        position++;
      }
      return '/${text.substring(start, position)}';
    }
    if (c == 0x5D || c == 0x3E || c == 0x29 || c == 0x7B || c == 0x7D) {
      position++;
      return _Operator(String.fromCharCode(c));
    }
    final start = position;
    while (position < text.length &&
        !_isWhitespace(text.codeUnitAt(position)) &&
        !_isDelimiter(text.codeUnitAt(position))) {
      position++;
    }
    final word = text.substring(start, position);
    if (word.isEmpty) {
      position++;
      return _Operator('');
    }
    final number = num.tryParse(word);
    if (number != null) return _NumberToken(number);
    return switch (word) {
      'true' => true,
      'false' => false,
      'null' => null,
      _ => _Operator(word),
    };
  }

  Map<String, Object?> _parseDictionary() {
    final map = <String, Object?>{};
    while (true) {
      skipWhitespace();
      if (isDone || text.codeUnitAt(position) != 0x2F) {
        if (!isDone && text.codeUnitAt(position) == 0x3E) position += 2;
        break;
      }
      final key = parseObject();
      if (key is! String) break;
      map[key.substring(1)] = parseObject();
    }
    return map;
  }

  String _parseLiteralString() {
    position++; // (
    final buffer = <int>[];
    var depth = 1;
    while (position < text.length) {
      final c = text.codeUnitAt(position++);
      if (c == 0x5C) {
        if (isDone) break;
        final next = text.codeUnitAt(position++);
        switch (next) {
          case 0x6E:
            buffer.add(0x0A);
          case 0x72:
            buffer.add(0x0D);
          case 0x74:
            buffer.add(0x09);
          case 0x62:
            buffer.add(0x08);
          case 0x66:
            buffer.add(0x0C);
          case 0x28:
          case 0x29:
          case 0x5C:
            buffer.add(next);
          case 0x0D:
            if (!isDone && text.codeUnitAt(position) == 0x0A) position++;
          case 0x0A:
            break;
          default:
            if (next >= 0x30 && next <= 0x37) {
              var octal = next - 0x30;
              for (var i = 0; i < 2 && position < text.length; i++) {
                final digit = text.codeUnitAt(position);
                if (digit < 0x30 || digit > 0x37) break;
                octal = octal * 8 + (digit - 0x30);
                position++;
              }
              buffer.add(octal & 0xFF);
            } else {
              buffer.add(next);
            }
        }
      } else if (c == 0x28) {
        depth++;
        buffer.add(c);
      } else if (c == 0x29) {
        if (--depth == 0) break;
        buffer.add(c);
      } else {
        buffer.add(c);
      }
    }
    return latin1.decode(buffer, allowInvalid: true);
  }

  String _parseHexString() {
    position++; // <
    final digits = StringBuffer();
    while (position < text.length) {
      final c = text.codeUnitAt(position++);
      if (c == 0x3E) break;
      if (_isHexDigit(c)) digits.writeCharCode(c);
    }
    var hex = digits.toString();
    if (hex.length.isOdd) hex = '${hex}0';
    final bytes = <int>[
      for (var i = 0; i < hex.length; i += 2)
        int.parse(hex.substring(i, i + 2), radix: 16),
    ];
    return latin1.decode(bytes, allowInvalid: true);
  }

  static bool _isHexDigit(int c) =>
      (c >= 0x30 && c <= 0x39) ||
      (c >= 0x41 && c <= 0x46) ||
      (c >= 0x61 && c <= 0x66);
}

class _NumberToken {
  const _NumberToken(this.value);
  final num value;
}
