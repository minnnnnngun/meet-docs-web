// v10 (2026-12-21): 새 파일. 회의록·할 일 검색이 함께 쓰는 검색 규칙과 찾은 글자 강조.
import 'package:flutter/material.dart';

/// 검색어를 띄어쓰기로 나눈 단어(소문자). 단어가 모두 들어 있어야 찾은 것으로 본다.
List<String> searchWords(String query) => query
    .toLowerCase()
    .split(RegExp(r'\s+'))
    .where((w) => w.isNotEmpty)
    .toList();

/// [text]에 [words]가 모두 들어 있는지(영문 대소문자 무시).
bool containsAllWords(String text, List<String> words) {
  final t = text.toLowerCase();
  return words.every(t.contains);
}

/// [text]에서 단어가 처음 나오는 곳 앞뒤 글만 잘라 보여 준다. 없으면 null.
String? searchSnippet(String text, List<String> words, {int radius = 36}) {
  final flat = text.replaceAll(RegExp(r'\s+'), ' ').trim();
  final lower = flat.toLowerCase();
  var at = -1;
  for (final w in words) {
    final i = lower.indexOf(w);
    if (i >= 0 && (at < 0 || i < at)) at = i;
  }
  if (at < 0) return null;
  final start = (at - radius).clamp(0, flat.length);
  final end = (at + radius * 2).clamp(0, flat.length);
  return '${start > 0 ? '…' : ''}${flat.substring(start, end).trim()}'
      '${end < flat.length ? '…' : ''}';
}

/// 찾은 단어를 진하게, 초록 바탕으로 보여 주는 글.
class HighlightText extends StatelessWidget {
  const HighlightText(
    this.text, {
    super.key,
    required this.words,
    required this.style,
    required this.highlight,
    this.maxLines,
  });

  final String text;
  final List<String> words;
  final TextStyle style;
  final TextStyle highlight;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    final spans = <TextSpan>[];
    final lower = text.toLowerCase();
    var i = 0;
    while (i < text.length) {
      var hit = -1;
      var len = 0;
      for (final w in words) {
        final j = lower.indexOf(w, i);
        if (j >= 0 && (hit < 0 || j < hit || (j == hit && w.length > len))) {
          hit = j;
          len = w.length;
        }
      }
      if (hit < 0) {
        spans.add(TextSpan(text: text.substring(i)));
        break;
      }
      if (hit > i) spans.add(TextSpan(text: text.substring(i, hit)));
      spans.add(
        TextSpan(text: text.substring(hit, hit + len), style: highlight),
      );
      i = hit + len;
    }
    return Text.rich(
      TextSpan(style: style, children: spans),
      maxLines: maxLines,
      overflow: maxLines == null ? null : TextOverflow.ellipsis,
    );
  }
}
