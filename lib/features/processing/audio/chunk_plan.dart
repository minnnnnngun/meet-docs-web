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
