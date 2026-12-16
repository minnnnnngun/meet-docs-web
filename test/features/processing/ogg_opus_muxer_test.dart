// v2 (2026-12-16): 새 테스트. Ogg Opus 묶기 검사.
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/features/processing/audio/ogg_opus_muxer.dart';

/// 파일을 페이지 단위로 읽는다: (flags, granule, 패킷 수, CRC가 맞는지).
List<(int, int, int, bool)> readPages(Uint8List d) {
  final pages = <(int, int, int, bool)>[];
  var o = 0;
  while (o < d.length) {
    expect(String.fromCharCodes(d.sublist(o, o + 4)), 'OggS');
    final v = ByteData.sublistView(d, o);
    final segs = d[o + 26];
    final lacing = d.sublist(o + 27, o + 27 + segs);
    final length = 27 + segs + lacing.fold<int>(0, (a, b) => a + b);
    final page = Uint8List.fromList(d.sublist(o, o + length));
    final stored = v.getUint32(22, Endian.little);
    ByteData.sublistView(page).setUint32(22, 0, Endian.little);
    final granule =
        v.getUint32(6, Endian.little) +
        v.getUint32(10, Endian.little) * 0x100000000;
    final packets = lacing.where((l) => l < 255).length;
    pages.add((d[o + 5], granule, packets, oggCrc32(page) == stored));
    o += length;
  }
  return pages;
}

void main() {
  test('CRC는 Ogg 규격 값과 같다', () {
    expect(oggCrc32(Uint8List.fromList('123456789'.codeUnits)), 0x89a1897f);
  });

  test('머리말·태그·음성 페이지로 묶고 끝 위치를 실제 길이에 맞춘다', () {
    // 16kHz 2초 = 20ms 패킷 100개.
    final packets = [
      for (var i = 0; i < 100; i++) Uint8List.fromList(List.filled(60, i)),
    ];
    final ogg = muxOggOpus(
      packets,
      List.filled(100, 960),
      inputSampleRate: 16000,
      totalSamples: 32000 - 100, // 마지막 패킷의 여백을 잘라야 한다
      preSkip: 104,
    );
    final pages = readPages(ogg);
    expect(pages.every((p) => p.$4), isTrue, reason: 'CRC');
    expect(pages.first.$1, 0x02); // 시작 페이지
    expect(pages.last.$1, 0x04); // 끝 페이지
    expect(pages.length, 2 + 2); // 50개씩 두 페이지
    expect(pages.skip(2).map((p) => p.$3).toList(), [50, 50]);
    expect(pages[2].$2, 104 + 50 * 960);
    expect(pages.last.$2, 104 + (32000 - 100) * 3);
    // OpusHead: 모노, 입력 표본화율 16000
    expect(String.fromCharCodes(ogg.sublist(28, 36)), 'OpusHead');
    final head = ByteData.sublistView(ogg, 28);
    expect(ogg[28 + 9], 1);
    expect(head.getUint16(10, Endian.little), 104);
    expect(head.getUint32(12, Endian.little), 16000);
  });

  test('255바이트가 넘는 패킷도 나눠 적는다', () {
    final ogg = muxOggOpus(
      [Uint8List(600), Uint8List(255)],
      [960, 960],
      inputSampleRate: 16000,
      totalSamples: 640,
    );
    final pages = readPages(ogg);
    expect(pages.every((p) => p.$4), isTrue);
    expect(pages.last.$3, 2);
  });
}
