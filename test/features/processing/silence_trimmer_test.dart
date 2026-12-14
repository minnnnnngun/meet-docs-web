import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/features/processing/audio/audio_preparer.dart';
import 'package:meet_docs_web/features/processing/audio/silence_trimmer.dart';

const _rate = 16000;

/// [parts]: (초, 진폭) — 진폭 0이면 배경 잡음만.
Float32List _signal(List<(double, double)> parts, {double noise = 0.0005}) {
  final rnd = Random(1);
  final out = <double>[];
  var t = 0;
  for (final (sec, amp) in parts) {
    for (var i = 0; i < (sec * _rate).round(); i++, t++) {
      final n = (rnd.nextDouble() * 2 - 1) * noise;
      out.add(amp * sin(2 * pi * 220 * t / _rate) + n);
    }
  }
  return Float32List.fromList(out);
}

int _loud(Float32List s, double over) => s.where((v) => v.abs() > over).length;

void main() {
  test('긴 무음은 잘라내고 말소리는 모두 남긴다', () {
    final input = _signal([(2, 0.3), (8, 0), (2, 0.3), (6, 0)]);
    final out = trimSilence(input, _rate);
    expect(out.length, lessThan(input.length * 0.4));
    expect(out.length, greaterThan(4 * _rate));
    expect(_loud(out, 0.2), _loud(input, 0.2));
  });

  test('짧은 쉼(1.5초 미만)은 그대로 둔다', () {
    final input = _signal([(2, 0.3), (1, 0), (2, 0.3)]);
    expect(trimSilence(input, _rate).length, input.length);
  });

  test('작게 녹음된 말소리도 잘라내지 않는다', () {
    final input = _signal([(3, 0.008), (5, 0), (3, 0.008)], noise: 0.0004);
    final out = trimSilence(input, _rate);
    expect(_loud(out, 0.006), _loud(input, 0.006));
    expect(out.length, lessThan(input.length));
  });

  test('빈 입력은 빈 출력', () {
    expect(trimSilence(Float32List(0), _rate), isEmpty);
  });

  test('조각은 7분이고 7분짜리 WAV가 한 요청 크기 안에 들어간다', () {
    expect(chunkSeconds, 420);
    expect(
      chunkSeconds * targetSampleRate * 2 + 44,
      lessThan(inlineLimitBytes),
    );
  });
}
