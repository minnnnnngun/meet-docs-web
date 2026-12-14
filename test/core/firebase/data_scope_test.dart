import 'dart:async';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/core/firebase/combine_latest.dart';
import 'package:meet_docs_web/core/firebase/data_scope.dart';

void main() {
  group('usageDayKey', () {
    test('한국 시간 기준 날짜가 바뀌는 순간에 바뀐다(보안 규칙과 같은 식)', () {
      // 2026-12-14 14:59:59Z = KST 23:59:59, 15:00Z = KST 다음 날 0시
      final before = usageDayKey(DateTime.utc(2026, 12, 14, 14, 59, 59));
      final after = usageDayKey(DateTime.utc(2026, 12, 14, 15));
      expect(int.parse(after), int.parse(before) + 1);
      expect(
        before,
        '${(DateTime.utc(2026, 12, 14, 14, 59, 59).millisecondsSinceEpoch + 32400000) ~/ 86400000}',
      );
    });
  });

  group('DataScope', () {
    final db = FakeFirebaseFirestore();

    test('팀은 최상위 컬렉션', () {
      expect(
        const DataScope.team().collection(db, 'meetings').path,
        'meetings',
      );
    });

    test('게스트는 users/{uid} 아래', () {
      const s = DataScope.guest('u3');
      expect(s.collection(db, 'meetings').path, 'users/u3/meetings');
      expect(s.isGuest, isTrue);
    });
  });

  group('combineLatestList', () {
    test('빈 목록이면 빈 리스트를 바로 낸다', () async {
      expect(await combineLatestList<int>(const []).first, isEmpty);
    });

    test('모두 한 번 이상 낸 뒤 최신 값들을 순서대로 낸다', () async {
      final a = StreamController<int>();
      final b = StreamController<int>();
      final out = <List<int>>[];
      final sub = combineLatestList([a.stream, b.stream]).listen(out.add);
      a.add(1);
      await pumpEventQueue();
      expect(out, isEmpty);
      b.add(2);
      a.add(3);
      await pumpEventQueue();
      expect(out, [
        [1, 2],
        [3, 2],
      ]);
      await sub.cancel();
    });
  });

  test('switchMapStream은 새 값이 오면 이전 내부 스트림을 버린다', () async {
    final src = StreamController<int>();
    final inner1 = StreamController<String>();
    final inner2 = StreamController<String>();
    final out = <String>[];
    final sub = switchMapStream(
      src.stream,
      (int v) => v == 1 ? inner1.stream : inner2.stream,
    ).listen(out.add);
    src.add(1);
    await pumpEventQueue();
    inner1.add('a');
    src.add(2);
    await pumpEventQueue();
    inner1.add('stale');
    inner2.add('b');
    await pumpEventQueue();
    expect(out, ['a', 'b']);
    expect(inner1.hasListener, isFalse);
    await sub.cancel();
  });
}
