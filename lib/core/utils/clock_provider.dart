import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 30초마다 현재 시각. 처리 중단(updatedAt이 10분 넘게 그대로) 표시는
/// 문서가 더 이상 바뀌지 않으므로 시간이 흐르는 것만으로 다시 그려야 한다.
final clockProvider = StreamProvider<DateTime>((ref) async* {
  yield DateTime.now();
  yield* Stream.periodic(const Duration(seconds: 30), (_) => DateTime.now());
});

/// 지금 시각(구독 전이면 시스템 시각).
DateTime nowFrom(WidgetRef ref) =>
    ref.watch(clockProvider).valueOrNull ?? DateTime.now();
