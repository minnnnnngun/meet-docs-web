import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/features/processing/audio/audio_preparer.dart';

void main() {
  const mb = 1024 * 1024;

  test('원본 그대로 보내는 크기는 base64로 늘어나도 요청 한도(20MB) 안이다', () {
    expect(inlineLimitBytes * 4 / 3 < 20 * mb, isTrue);
  });

  test('작고 3분 이하인 파일은 원본 그대로', () {
    expect(planAudio(3 * mb, 180), AudioPlan.inline);
  });

  test('3분이 넘으면 나눠서 동시에 받아쓴다', () {
    expect(planAudio(3 * mb, 181), AudioPlan.chunk);
    expect(planAudio(10 * mb, 2400), AudioPlan.chunk);
  });

  test('길이를 모르면 잘라서 보낸다', () {
    expect(planAudio(10 * mb, null), AudioPlan.chunk);
  });

  test('크면 잘라서 보낸다', () {
    expect(planAudio(40 * mb, 120), AudioPlan.chunk);
  });

  test('2시간이 넘으면 거부한다', () {
    expect(planAudio(40 * mb, 7300), AudioPlan.tooLong);
    expect(planAudio(5 * mb, 7300), AudioPlan.tooLong);
  });
}
