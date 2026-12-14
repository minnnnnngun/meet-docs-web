import 'dart:math';
import 'dart:typed_data';

/// 긴 무음 구간을 잘라 AI에 보내는 음성 길이(=토큰)를 줄인다.
///
/// 20ms 단위로 소리 크기(RMS)를 재고, 배경 잡음 수준(하위 10%)의 3배보다
/// 작으면 무음으로 본다. [minSilenceSec] 이상 이어지는 무음만 잘라내며,
/// 말이 끊기지 않도록 앞뒤로 [keepSilenceSec]의 절반씩은 남긴다.
Float32List trimSilence(
  Float32List samples,
  int sampleRate, {
  double minSilenceSec = 1.5,
  double keepSilenceSec = 0.4,
}) {
  final frame = sampleRate ~/ 50; // 20ms
  final frames = samples.length ~/ frame;
  if (frames == 0) return samples;

  final rms = List<double>.generate(frames, (f) {
    var sum = 0.0;
    for (var i = f * frame; i < (f + 1) * frame; i++) {
      sum += samples[i] * samples[i];
    }
    return sqrt(sum / frame);
  });
  final sorted = [...rms]..sort();
  final noiseFloor = sorted[(frames * 0.1).floor()];
  final threshold = max(noiseFloor * 3, 0.0015);

  final minRun = (minSilenceSec * 50).ceil();
  final keepEach = (keepSilenceSec * 50 / 2).ceil();

  // 남길 프레임 구간 [start, end).
  final keep = <(int, int)>[];
  var f = 0;
  while (f < frames) {
    if (rms[f] >= threshold) {
      final start = f;
      while (f < frames && rms[f] >= threshold) {
        f++;
      }
      keep.add((start, f));
      continue;
    }
    final start = f;
    while (f < frames && rms[f] < threshold) {
      f++;
    }
    if (f - start < minRun) {
      keep.add((start, f));
    } else {
      keep.add((start, start + keepEach));
      keep.add((f - keepEach, f));
    }
  }

  final out = BytesBuilder(copy: false);
  final view = samples.buffer.asUint8List(
    samples.offsetInBytes,
    samples.lengthInBytes,
  );
  const b = Float32List.bytesPerElement;
  for (final (s, e) in keep) {
    out.add(Uint8List.sublistView(view, s * frame * b, e * frame * b));
  }
  // 프레임에 못 들어간 끝자락은 그대로 붙인다.
  out.add(Uint8List.sublistView(view, frames * frame * b));
  return Float32List.view(out.takeBytes().buffer);
}
