// v7 (2026-12-16): 새 파일. 양식을 골랐을 때 회의에 들어갈 값과, 정리 양식 기억 테스트.
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/core/storage/pref_store.dart';
import 'package:meet_docs_web/features/template/model/template_choice.dart';
import 'package:meet_docs_web/features/template/model/template_model.dart';

void main() {
  final templates = [
    Template(
      id: 't1',
      name: '주간 회의',
      agendaItems: ['진행 상황', '다음 계획'],
      participants: ['홍길동'],
    ),
    Template(id: 'h1', name: '올린 양식', hwpForm: Uint8List.fromList([1])),
  ];

  test('기본·버서커·사용자 양식이 목록에 순서대로 나온다', () {
    expect(templateOptions(templates).keys, [
      '',
      berserkerTemplateId,
      't1',
      'h1',
    ]);
  });

  test('양식마다 안건 칸과 참석자를 정한다', () {
    expect(templateChoice('', templates)!.sections, isEmpty);
    expect(templateChoice('', templates)!.id, isNull);
    expect(templateChoice(berserkerTemplateId, templates)!.sections, [
      berserkerFormMarker,
    ]);
    final t1 = templateChoice('t1', templates)!;
    expect(t1.sections, ['진행 상황', '다음 계획']);
    expect(t1.participants, ['홍길동']);
    // 안건 칸 없이 HWP만 올린 양식은 버서커처럼 정리한다.
    expect(templateChoice('h1', templates)!.sections, [berserkerFormMarker]);
    expect(templateChoice('없는 양식', templates), isNull);
  });

  test('정리 양식을 기억한다', () {
    writePref(defaultTemplatePrefKey, 't1');
    expect(readPref(defaultTemplatePrefKey), 't1');
  });
}
