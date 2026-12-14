import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/features/processing/audio/audio_cache.dart';

void main() {
  test('넣고 꺼내고 지운다', () async {
    final c = MemoryAudioCache();
    await c.put('m1', Uint8List.fromList([1, 2]), 'a.mp3');
    final got = await c.get('m1');
    expect(got?.bytes, [1, 2]);
    expect(got?.fileName, 'a.mp3');
    await c.remove('m1');
    expect(await c.get('m1'), isNull);
  });

  test('오래된 음성은 정리한다', () async {
    var now = DateTime(2026, 12, 14);
    final c = MemoryAudioCache(now: () => now);
    await c.put('old', Uint8List(1), 'a.mp3');
    now = now.add(const Duration(days: 4));
    await c.put('new', Uint8List(1), 'b.mp3');
    await c.prune(const Duration(days: 3));
    expect(await c.get('old'), isNull);
    expect(await c.get('new'), isNotNull);
  });
}
