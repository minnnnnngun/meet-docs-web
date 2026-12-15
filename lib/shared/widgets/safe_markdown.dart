import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';

/// 회의록 속 그림 주소(![..](http...))는 불러오지 않는다.
/// 외부 주소에 접속하면 보는 사람의 IP가 그 주소 주인에게 넘어가기 때문.
/// 대신 [그림: 대체 글]만 보여 준다.
Widget blockedMarkdownImage(MarkdownImageConfig config) {
  final alt = (config.alt ?? '').trim();
  return Text('[그림${alt.isEmpty ? '' : ': $alt'}]');
}
