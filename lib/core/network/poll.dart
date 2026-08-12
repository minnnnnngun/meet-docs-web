import 'dart:async';
import 'package:dio/dio.dart';

// STT·AI 분석처럼 서버가 즉시 응답하지 않고 백그라운드로 처리하는 작업의 완료를
// 상태 엔드포인트를 주기적으로 조회(폴링)해 기다린다. 두 엔드포인트 모두
// {status: idle|processing|completed|failed, error} 형태로 응답해 공용으로 쓴다.
Future<void> pollUntilDone(
  Dio dio,
  String statusUrl, {
  String timeoutMessage = '처리가 시간 내에 끝나지 않았습니다. 잠시 후 다시 시도해주세요.',
  Duration interval = const Duration(seconds: 3),
  Duration timeout = const Duration(minutes: 30),
}) async {
  final deadline = DateTime.now().add(timeout);

  while (DateTime.now().isBefore(deadline)) {
    await Future.delayed(interval);
    Response res;
    try {
      res = await dio.get(
        statusUrl,
        options: Options(validateStatus: (s) => s != null && s < 500),
      );
    } catch (_) {
      // 일시적 네트워크 오류는 무시하고 다음 폴링에서 재시도
      continue;
    }
    final data = res.data;
    final status = (data is Map) ? data['status'] as String? : null;
    if (status == 'completed') return;
    if (status == 'failed') {
      final err = (data is Map ? data['error'] : null) ?? '처리에 실패했습니다';
      throw Exception(err);
    }
    // 'processing'/'idle' → 계속 폴링
  }
  throw Exception(timeoutMessage);
}
