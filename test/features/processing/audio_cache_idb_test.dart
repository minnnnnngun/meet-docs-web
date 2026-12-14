@TestOn('browser')
library;

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/features/processing/audio/audio_cache_idb.dart';

void main() {
  test('IndexedDB에 넣고 꺼내고 지운다', () async {
    final c = IndexedDbAudioCache(
      dbName: 'test-${DateTime.now().microsecondsSinceEpoch}',
    );
    expect(await c.has('m1'), isFalse);
    await c.put('m1', Uint8List.fromList([1, 2, 3]), '회의.mp3');
    expect(await c.has('m1'), isTrue);
    final got = await c.get('m1');
    expect(got?.bytes, [1, 2, 3]);
    expect(got?.fileName, '회의.mp3');

    await c.prune(const Duration(days: 3));
    expect(await c.has('m1'), isTrue, reason: '방금 넣은 것은 지우지 않는다');
    await c.prune(Duration.zero);
    expect(await c.has('m1'), isFalse, reason: '기준보다 오래되면 지운다');

    await c.put('m2', Uint8List(1), 'b.wav');
    await c.remove('m2');
    expect(await c.get('m2'), isNull);
  });
}
