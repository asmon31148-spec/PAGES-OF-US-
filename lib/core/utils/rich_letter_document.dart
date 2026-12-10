import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Bitmask flags for inline WYSIWYG character styling inside love letters.
class RichTextFormatBit {
  RichTextFormatBit._();

  static const int bold = 1;
  static const int italic = 2;
  static const int underline = 4;
  static const int heading = 8;
}

class RichLetterImage {
  final String url;
  final String style; // 'rounded' | 'polaroid' | 'full'

  const RichLetterImage({
    required this.url,
    this.style = 'rounded',
  });

  factory RichLetterImage.fromJson(Map<dynamic, dynamic> json) {
    final styleRaw = json['style']?.toString().trim() ?? 'rounded';
    const allowed = {'rounded', 'polaroid', 'full'};
    return RichLetterImage(
      url: json['url']?.toString().trim() ?? '',
      style: allowed.contains(styleRaw) ? styleRaw : 'rounded',
    );
  }

  Map<String, String> toJson() => {
        'url': url,
        'style': style,
      };
}

class RichLetterSpanRun {
  final int start;
  final int end;
  final int mask;

  const RichLetterSpanRun({
    required this.start,
    required this.end,
    required this.mask,
  });

  List<int> toJson() => [start, end, mask];
}

/// Structured WYSIWYG letter payload serialized to JSON (`v: 2`) while staying
/// backwards-compatible with legacy plain-text and Markdown letters.
class RichLetterDocument {
  final String text;
  final List<RichLetterSpanRun> spans;
  final String align; // 'left' | 'center' | 'right'
  final String fontFamily;
  final double fontSize;
  final List<RichLetterImage> images;

  const RichLetterDocument({
    required this.text,
    this.spans = const [],
    this.align = 'left',
    this.fontFamily = 'Georgia',
    this.fontSize = 16.0,
    this.images = const [],
  });

  factory RichLetterDocument.empty() => const RichLetterDocument(text: '');

  TextAlign get textAlign {
    switch (align) {
      case 'center':
        return TextAlign.center;
      case 'right':
        return TextAlign.right;
      default:
        return TextAlign.left;
    }
  }

  static String alignToString(TextAlign align) {
    switch (align) {
      case TextAlign.center:
        return 'center';
      case TextAlign.right:
        return 'right';
      default:
        return 'left';
    }
  }

  /// Decodes either a `v: 2` JSON rich document or legacy Markdown/plain body.
  factory RichLetterDocument.parse(String raw) {
    final trimmedLeft = raw.trimLeft();
    if (trimmedLeft.startsWith('{')) {
      try {
        final decoded = jsonDecode(trimmedLeft);
        if (decoded is Map && decoded.containsKey('text')) {
          final text = decoded['text']?.toString() ?? '';
          final len = text.length;
          final rawSpans = decoded['spans'];
          final parsedSpans = <RichLetterSpanRun>[];
          if (rawSpans is List) {
            for (final item in rawSpans) {
              if (item is List && item.length >= 3) {
                final s = (item[0] as num?)?.toInt() ?? 0;
                final e = (item[1] as num?)?.toInt() ?? 0;
                final m = (item[2] as num?)?.toInt() ?? 0;
                final cs = s.clamp(0, len);
                final ce = e.clamp(cs, len);
                if (ce > cs && m != 0) {
                  parsedSpans.add(RichLetterSpanRun(start: cs, end: ce, mask: m));
                }
              }
            }
          }

          final rawImages = decoded['images'];
          final parsedImages = <RichLetterImage>[];
          if (rawImages is List) {
            for (final item in rawImages) {
              if (item is Map) {
                final img = RichLetterImage.fromJson(item);
                if (img.url.isNotEmpty) parsedImages.add(img);
              }
            }
          }

          final alignRaw = decoded['align']?.toString() ?? 'left';
          final align = (alignRaw == 'center' || alignRaw == 'right') ? alignRaw : 'left';
          final fontRaw = decoded['font']?.toString() ?? 'Georgia';
          final sizeRaw = (decoded['size'] as num?)?.toDouble() ?? 16.0;

          return RichLetterDocument(
            text: text,
            spans: parsedSpans,
            align: align,
            fontFamily: fontRaw.isNotEmpty ? fontRaw : 'Georgia',
            fontSize: sizeRaw.clamp(13.0, 24.0),
            images: parsedImages,
          );
        }
      } catch (_) {
        // Fall through to legacy parser when raw JSON isn't a RichLetterDocument.
      }
    }

    return _parseLegacyMarkdown(raw);
  }

  static RichLetterDocument _parseLegacyMarkdown(String raw) {
    final images = <RichLetterImage>[];
    final imgRegex = RegExp(r'\[\[img:([^\]|]+)(?:\|([^\]]+))?\]\]');
    final strippedText = raw
        .replaceAllMapped(imgRegex, (m) {
          final url = m.group(1)?.trim() ?? '';
          final style = m.group(2)?.trim() ?? 'rounded';
          if (url.isNotEmpty) {
            images.add(RichLetterImage(url: url, style: style));
          }
          return '';
        })
        .replaceAll(RegExp(r'\n{3,}'), '\n\n')
        .trim();

    final out = StringBuffer();
    final spans = <RichLetterSpanRun>[];
    final tokenRegex = RegExp(r'(\*\*[^*\n]+\*\*|__[^_\n]+__|\*[^*\n]+\*)');
    int lastEnd = 0;

    for (final m in tokenRegex.allMatches(strippedText)) {
      if (m.start > lastEnd) {
        out.write(strippedText.substring(lastEnd, m.start));
      }
      final tok = m.group(0)!;
      final runStart = out.length;
      if (tok.startsWith('**') && tok.endsWith('**') && tok.length > 4) {
        final inner = tok.substring(2, tok.length - 2);
        out.write(inner);
        spans.add(RichLetterSpanRun(
          start: runStart,
          end: out.length,
          mask: RichTextFormatBit.bold,
        ));
      } else if (tok.startsWith('__') && tok.endsWith('__') && tok.length > 4) {
        final inner = tok.substring(2, tok.length - 2);
        out.write(inner);
        spans.add(RichLetterSpanRun(
          start: runStart,
          end: out.length,
          mask: RichTextFormatBit.underline,
        ));
      } else if (tok.startsWith('*') && tok.endsWith('*') && tok.length > 2) {
        final inner = tok.substring(1, tok.length - 1);
        out.write(inner);
        spans.add(RichLetterSpanRun(
          start: runStart,
          end: out.length,
          mask: RichTextFormatBit.italic,
        ));
      } else {
        out.write(tok);
      }
      lastEnd = m.end;
    }
    if (lastEnd < strippedText.length) {
      out.write(strippedText.substring(lastEnd));
    }

    return RichLetterDocument(
      text: out.toString(),
      spans: spans,
      images: images,
    );
  }

  String encode() {
    return jsonEncode({
      'v': 2,
      'text': text,
      'spans': spans.map((s) => s.toJson()).toList(),
      'align': align,
      'font': fontFamily,
      'size': fontSize,
      'images': images.map((i) => i.toJson()).toList(),
    });
  }

  /// Expands [runs] into per-character masks aligned with [text.length].
  static List<int> expandMasks(String text, List<RichLetterSpanRun> runs) {
    final len = text.length;
    final masks = List<int>.filled(len, 0);
    for (final r in runs) {
      final s = r.start.clamp(0, len);
      final e = r.end.clamp(s, len);
      for (var i = s; i < e; i++) {
        masks[i] |= r.mask;
      }
    }
    return masks;
  }

  /// Compresses per-character [masks] into minimal contiguous [RichLetterSpanRun]s.
  static List<RichLetterSpanRun> compressMasks(List<int> masks) {
    final runs = <RichLetterSpanRun>[];
    int? runStart;
    int runMask = 0;

    for (var i = 0; i < masks.length; i++) {
      final m = masks[i];
      if (m == 0) {
        if (runStart != null) {
          runs.add(RichLetterSpanRun(start: runStart, end: i, mask: runMask));
          runStart = null;
          runMask = 0;
        }
      } else if (runStart == null) {
        runStart = i;
        runMask = m;
      } else if (m != runMask) {
        runs.add(RichLetterSpanRun(start: runStart, end: i, mask: runMask));
        runStart = i;
        runMask = m;
      }
    }
    if (runStart != null) {
      runs.add(RichLetterSpanRun(start: runStart, end: masks.length, mask: runMask));
    }
    return runs;
  }

  static TextStyle styleForMask(TextStyle baseStyle, int mask, {bool isComposing = false}) {
    var result = baseStyle;
    if ((mask & RichTextFormatBit.heading) != 0) {
      final baseSize = baseStyle.fontSize ?? 16.0;
      result = result.copyWith(
        fontSize: baseSize * 1.28,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.2,
      );
    }
    if ((mask & RichTextFormatBit.bold) != 0) {
      result = result.copyWith(fontWeight: FontWeight.bold);
    }
    if ((mask & RichTextFormatBit.italic) != 0) {
      result = result.copyWith(fontStyle: FontStyle.italic);
    }
    if ((mask & RichTextFormatBit.underline) != 0 || isComposing) {
      result = result.copyWith(decoration: TextDecoration.underline);
    }
    return result;
  }

  /// Builds styled [InlineSpan] segments directly from flattened character masks.
  static List<InlineSpan> buildMaskSpans(
    String text,
    List<int> masks,
    TextStyle baseStyle, {
    TextRange? composing,
  }) {
    if (text.isEmpty) {
      return [TextSpan(text: '', style: baseStyle)];
    }

    final safeLen = text.length;
    final hasComposing = composing != null &&
        composing.isValid &&
        !composing.isCollapsed &&
        composing.start >= 0 &&
        composing.end <= safeLen;
    final compStart = hasComposing ? composing.start : -1;
    final compEnd = hasComposing ? composing.end : -1;

    final children = <InlineSpan>[];
    int segStart = 0;
    int segMask = masks.isNotEmpty ? masks[0] : 0;
    bool segComp = hasComposing && 0 >= compStart && 0 < compEnd;

    for (var i = 1; i < safeLen; i++) {
      final m = i < masks.length ? masks[i] : 0;
      final c = hasComposing && i >= compStart && i < compEnd;
      if (m != segMask || c != segComp) {
        children.add(
          TextSpan(
            text: text.substring(segStart, i),
            style: styleForMask(baseStyle, segMask, isComposing: segComp),
          ),
        );
        segStart = i;
        segMask = m;
        segComp = c;
      }
    }

    children.add(
      TextSpan(
        text: text.substring(segStart),
        style: styleForMask(baseStyle, segMask, isComposing: segComp),
      ),
    );
    return children;
  }

  static List<InlineSpan> buildStyledSpans(
    RichLetterDocument doc,
    TextStyle baseStyle,
  ) {
    final masks = expandMasks(doc.text, doc.spans);
    return buildMaskSpans(doc.text, masks, baseStyle);
  }
}

/// Live WYSIWYG [TextEditingController] rendering inline bold, italic, underline,
/// and heading styles directly inside the editable canvas without Markdown tokens.
class WysiwygLetterController extends TextEditingController {
  List<int> _masks = [];
  int _activeMask = 0;
  bool _manualOverride = false;

  WysiwygLetterController({super.text});

  int get activeMask => _activeMask;

  bool isBitActive(int bit) {
    final sel = selection;
    if (sel.isValid && !sel.isCollapsed && text.isNotEmpty) {
      final start = sel.start.clamp(0, text.length);
      final end = sel.end.clamp(start, text.length);
      if (end > start) {
        for (var i = start; i < end; i++) {
          final m = i < _masks.length ? _masks[i] : 0;
          if ((m & bit) == 0) return false;
        }
        return true;
      }
    }
    return (_activeMask & bit) != 0;
  }

  void loadFromDocument(RichLetterDocument doc) {
    _masks = RichLetterDocument.expandMasks(doc.text, doc.spans);
    _activeMask = _masks.isNotEmpty ? _masks.last : 0;
    _manualOverride = false;
    super.value = TextEditingValue(
      text: doc.text,
      selection: TextSelection.collapsed(offset: doc.text.length),
    );
  }

  List<RichLetterSpanRun> exportSpans() {
    if (_masks.length != text.length) {
      _syncMaskLength(text.length);
    }
    return RichLetterDocument.compressMasks(_masks);
  }

  void _syncMaskLength(int targetLength) {
    if (_masks.length == targetLength) return;
    if (_masks.length < targetLength) {
      _masks = [
        ..._masks,
        ...List<int>.filled(targetLength - _masks.length, _activeMask),
      ];
    } else {
      _masks = _masks.sublist(0, targetLength);
    }
  }

  @override
  set value(TextEditingValue newValue) {
    final oldText = value.text;
    final oldSel = value.selection;
    final newText = newValue.text;

    if (oldText != newText) {
      if (_masks.length != oldText.length) {
        _syncMaskLength(oldText.length);
      }
      final minLen = math.min(oldText.length, newText.length);
      int prefixLen = 0;
      while (prefixLen < minLen &&
          oldText.codeUnitAt(prefixLen) == newText.codeUnitAt(prefixLen)) {
        prefixLen++;
      }

      final maxSuffix = math.min(
        oldText.length - prefixLen,
        newText.length - prefixLen,
      );
      int suffixLen = 0;
      while (suffixLen < maxSuffix &&
          oldText.codeUnitAt(oldText.length - 1 - suffixLen) ==
              newText.codeUnitAt(newText.length - 1 - suffixLen)) {
        suffixLen++;
      }

      final insertedCount = newText.length - prefixLen - suffixLen;
      _masks = <int>[
        ..._masks.sublist(0, prefixLen),
        if (insertedCount > 0) ...List<int>.filled(insertedCount, _activeMask),
        ..._masks.sublist(oldText.length - suffixLen),
      ];
      _manualOverride = false;
    } else if (!_manualOverride &&
        newValue.selection.isValid &&
        newValue.selection.isCollapsed &&
        newValue.selection != oldSel) {
      final caret = newValue.selection.baseOffset.clamp(0, newText.length);
      if (caret > 0 && caret - 1 < _masks.length) {
        _activeMask = _masks[caret - 1];
      } else {
        _activeMask = 0;
      }
    }

    super.value = newValue;
  }

  @override
  set text(String newText) {
    _masks = List<int>.filled(newText.length, 0);
    _activeMask = 0;
    _manualOverride = false;
    super.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: newText.length),
    );
  }

  void toggleBit(int bit) {
    if (_masks.length != text.length) {
      _syncMaskLength(text.length);
    }
    final sel = selection;
    if (sel.isValid && !sel.isCollapsed && text.isNotEmpty) {
      final start = sel.start.clamp(0, text.length);
      final end = sel.end.clamp(start, text.length);
      if (end > start) {
        final alreadyAllSet = isBitActive(bit);
        for (var i = start; i < end; i++) {
          if (alreadyAllSet) {
            _masks[i] &= ~bit;
          } else {
            _masks[i] |= bit;
          }
        }
        _activeMask = alreadyAllSet ? (_activeMask & ~bit) : (_activeMask | bit);
        _manualOverride = false;
        notifyListeners();
        return;
      }
    }

    _activeMask ^= bit;
    _manualOverride = true;
    notifyListeners();
  }

  void insertBulletLine() {
    final t = text;
    final pos = selection.isValid ? selection.start.clamp(0, t.length) : t.length;
    final prefix = (pos == 0 || t[pos - 1] == '\n') ? '• ' : '\n• ';
    final nextText = t.replaceRange(pos, pos, prefix);
    value = TextEditingValue(
      text: nextText,
      selection: TextSelection.collapsed(offset: pos + prefix.length),
    );
  }

  void insertNumberedLine() {
    final t = text;
    final pos = selection.isValid ? selection.start.clamp(0, t.length) : t.length;
    final before = t.substring(0, pos);
    final lines = before.split('\n');
    int nextNum = 1;
    for (var i = lines.length - 1; i >= 0; i--) {
      final line = lines[i].trimLeft();
      if (line.isEmpty) continue;
      final m = RegExp(r'^(\d+)\.\s').firstMatch(line);
      if (m != null) {
        nextNum = (int.tryParse(m.group(1)!) ?? 0) + 1;
      }
      break;
    }
    final needsNewline = pos > 0 && t[pos - 1] != '\n';
    final insertion = '${needsNewline ? '\n' : ''}$nextNum. ';
    final nextText = t.replaceRange(pos, pos, insertion);
    value = TextEditingValue(
      text: nextText,
      selection: TextSelection.collapsed(offset: pos + insertion.length),
    );
  }

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final baseStyle = style ?? DefaultTextStyle.of(context).style;
    if (_masks.length != text.length) {
      _syncMaskLength(text.length);
    }
    return TextSpan(
      style: baseStyle,
      children: RichLetterDocument.buildMaskSpans(
        text,
        _masks,
        baseStyle,
        composing: withComposing ? value.composing : null,
      ),
    );
  }
}
