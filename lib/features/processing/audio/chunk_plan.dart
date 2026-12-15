import 'dart:math' as math;
import 'dart:typed_data';

/// 조각이 이보다 짧으면 요청 수만 늘고 문맥이 끊긴다.
const minChunkSeconds = 90;

/// 조각이 이보다 길면 받아쓴 글이 출력 한도에 걸려 끊길 수 있다.
const maxChunkSeconds = 420;

/// 자를 자리를 찾을 때 목표 지점 앞뒤로 살펴보는 범위(초).
const cutSearchSeconds = 5;

/// 전체 샘플을 [chunkSeconds] 단위의 (시작, 끝) 범위로 나눈다.
List<(int, int)> chunkRanges(
  int totalSamples,
  int sampleRate, {
  int chunkSeconds = 300,
}) {
  final size = sampleRate * chunkSeconds;
  return [
    for (var start = 0; start < totalSamples; start += size)
      (start, start + size < totalSamples ? start + size : totalSamples),
  ];
}

/// 녹음 길이에 맞춘 조각 수. 동시에 받아쓰는 [concurrency]개가 모두 일하고
/// 같은 때에 끝나도록, 조각 수를 [concurrency]의 배수로 맞춘다.
/// 예) 12분·동시 3개 → 4분 조각 3개(한 번에 끝). 지금처럼 7분씩 자르면
///     7분+5분 2개라 7분을 기다리고 한 자리는 논다.
int adaptiveChunkCount(int totalSeconds, {required int concurrency}) {
  if (totalSeconds <= 0) return 0;
  final c = math.max(1, concurrency);
  // 최대 길이를 넘지 않으려면 몇 차례(round) 돌아야 하는지.
  final rounds = (totalSeconds / (c * maxChunkSeconds)).ceil();
  var count = rounds * c;
  // 너무 잘게 쪼개지면 최소 길이에 맞춰 줄인다.
  final atMost = math.max(1, totalSeconds ~/ minChunkSeconds);
  if (count > atMost) count = atMost;
  return count;
}

/// [samples]를 [count]개로 고르게 나누되, 목표 지점 앞뒤 [cutSearchSeconds]초
/// 안에서 가장 조용한 순간에 자른다(말 중간에서 끊기지 않게).
List<(int, int)> quietChunkRanges(
  Float32List samples,
  int sampleRate,
  int count,
) {
  final total = samples.length;
  if (total == 0 || count <= 0) return const [];
  if (count == 1) return [(0, total)];

  final frame = math.max(1, sampleRate ~/ 50); // 20ms
  final search = sampleRate * cutSearchSeconds;
  // 조각이 최소 길이의 절반보다 짧아지지 않게 자를 자리를 제한한다.
  final gap = math.min(total ~/ count ~/ 2, sampleRate * minChunkSeconds ~/ 2);

  final cuts = <int>[0];
  for (var k = 1; k < count; k++) {
    final target = total * k ~/ count;
    final lo = math.max(cuts.last + gap, target - search);
    final hi = math.min(total - gap, target + search);
    cuts.add(
      hi <= lo
          ? target.clamp(cuts.last + 1, total - 1)
          : _quietest(samples, lo, hi, frame),
    );
  }
  cuts.add(total);
  return [for (var i = 0; i + 1 < cuts.length; i++) (cuts[i], cuts[i + 1])];
}

/// [lo, hi) 안에서 에너지가 가장 작은 20ms 구간의 가운데.
int _quietest(Float32List s, int lo, int hi, int frame) {
  var best = lo;
  var bestEnergy = double.infinity;
  for (var start = lo; start + frame <= hi; start += frame) {
    var e = 0.0;
    for (var i = start; i < start + frame; i++) {
      e += s[i] * s[i];
    }
    if (e < bestEnergy) {
      bestEnergy = e;
      best = start + frame ~/ 2;
    }
  }
  return best;
}
