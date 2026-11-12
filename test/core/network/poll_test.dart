import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/core/network/poll.dart';

/// 상태 엔드포인트 응답을 순서대로 돌려주는 가짜 어댑터.
/// 각 항목은 {status: ..} 같은 응답 본문이거나, 네트워크 오류를 흉내 낼 DioException.
class _ScriptedAdapter implements HttpClientAdapter {
  _ScriptedAdapter(this.script);

  final List<Object> script;
  int calls = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final step = script[calls < script.length ? calls : script.length - 1];
    calls++;
    if (step is DioException) throw step;
    return ResponseBody.fromString(
      jsonEncode(step),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Dio _dioWith(_ScriptedAdapter adapter) =>
    Dio(BaseOptions(baseUrl: 'http://test'))..httpClientAdapter = adapter;

const _fast = Duration(milliseconds: 1);

void main() {
  test('processing 뒤 completed가 오면 끝난다', () async {
    final adapter = _ScriptedAdapter([
      {'status': 'processing'},
      {'status': 'processing'},
      {'status': 'completed'},
    ]);

    await pollUntilDone(_dioWith(adapter), '/status', interval: _fast);

    expect(adapter.calls, 3);
  });

  test('failed면 서버가 준 오류 메시지로 예외를 던진다', () async {
    final adapter = _ScriptedAdapter([
      {'status': 'processing'},
      {'status': 'failed', 'error': '서버가 재시작되어 처리가 중단되었습니다.'},
    ]);

    await expectLater(
      pollUntilDone(_dioWith(adapter), '/status', interval: _fast),
      throwsA(
        isA<Exception>().having(
          (e) => e.toString(),
          'message',
          contains('서버가 재시작되어 처리가 중단되었습니다.'),
        ),
      ),
    );
  });

  test('failed인데 오류 메시지가 없으면 기본 문구를 쓴다', () async {
    final adapter = _ScriptedAdapter([
      {'status': 'failed'},
    ]);

    await expectLater(
      pollUntilDone(_dioWith(adapter), '/status', interval: _fast),
      throwsA(
        isA<Exception>().having(
          (e) => e.toString(),
          'message',
          contains('처리에 실패했습니다'),
        ),
      ),
    );
  });

  test('일시적인 네트워크 오류는 넘기고 계속 조회한다', () async {
    final adapter = _ScriptedAdapter([
      DioException.connectionError(
        requestOptions: RequestOptions(path: '/status'),
        reason: 'offline',
      ),
      {'status': 'completed'},
    ]);

    await pollUntilDone(_dioWith(adapter), '/status', interval: _fast);

    expect(adapter.calls, 2);
  });

  test('제한 시간 안에 끝나지 않으면 timeoutMessage로 예외를 던진다', () async {
    final adapter = _ScriptedAdapter([
      {'status': 'processing'},
    ]);

    await expectLater(
      pollUntilDone(
        _dioWith(adapter),
        '/status',
        interval: _fast,
        timeout: const Duration(milliseconds: 30),
        timeoutMessage: '시간 초과',
      ),
      throwsA(
        isA<Exception>().having((e) => e.toString(), 'message', contains('시간 초과')),
      ),
    );
  });
}
