import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/core/network/error_message.dart';

final _req = RequestOptions(path: '/api/meetings');

DioException _http(int code, [Object? data]) => DioException.badResponse(
  statusCode: code,
  requestOptions: _req,
  response: Response(requestOptions: _req, statusCode: code, data: data),
);

void main() {
  test('Dio 예외가 아니면 원래 문자열을 그대로 쓴다', () {
    expect(friendlyError(Exception('boom')), contains('boom'));
  });

  test('시간 초과는 서버 지연 안내로 바꾼다', () {
    final e = DioException.receiveTimeout(
      timeout: const Duration(seconds: 1),
      requestOptions: _req,
    );
    expect(friendlyError(e), startsWith('서버 응답이 지연되고 있어요'));
  });

  test('연결 실패는 인터넷 연결 안내로 바꾼다', () {
    final e = DioException.connectionError(requestOptions: _req, reason: 'x');
    expect(friendlyError(e), '서버에 연결할 수 없어요. 인터넷 연결을 확인해주세요.');
  });

  test('서버가 detail을 주면 그 문구를 우선한다', () {
    expect(
      friendlyError(_http(404, {'detail': '음성 파일이 없습니다'})),
      '음성 파일이 없습니다',
    );
  });

  test('detail이 없으면 상태코드별 기본 문구를 쓴다', () {
    expect(friendlyError(_http(404)), startsWith('대상을 찾을 수 없어요'));
    expect(friendlyError(_http(413)), '파일이 너무 큽니다 (최대 150MB).');
    expect(friendlyError(_http(500)), '서버 처리 중 오류가 발생했어요.');
    expect(friendlyError(_http(503)), 'AI 서비스가 일시적으로 준비되지 않았어요.');
  });

  test('본문이 문자열이면 그 문자열을 쓴다', () {
    expect(friendlyError(_http(502, 'Bad Gateway')), 'Bad Gateway');
  });
}
