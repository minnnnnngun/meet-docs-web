import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/core/network/error_message.dart';
import 'package:meet_docs_web/features/processing/ai/errors.dart';

void main() {
  test('권한 거부는 접근 권한 안내로 바꾼다', () {
    expect(
      friendlyError(
        FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied'),
      ),
      '접근 권한이 없습니다',
    );
  });

  test('연결 불가는 인터넷 연결 안내로 바꾼다', () {
    expect(
      friendlyError(
        FirebaseException(plugin: 'cloud_firestore', code: 'unavailable'),
      ),
      '서버에 연결할 수 없습니다. 인터넷 연결을 확인해 주세요',
    );
  });

  test('팝업을 닫은 로그인 취소는 그 사실을 알려 준다', () {
    expect(
      friendlyError(
        FirebaseException(
          plugin: 'firebase_auth',
          code: 'popup-closed-by-user',
        ),
      ),
      '로그인 창이 닫혔습니다',
    );
  });

  test('사용자용 오류는 메시지를 그대로 쓴다', () {
    expect(
      friendlyError(const UserFacingException('AI 정리 결과를 읽지 못했습니다')),
      'AI 정리 결과를 읽지 못했습니다',
    );
  });

  test('그 밖의 Firebase 오류는 message를 쓴다', () {
    expect(
      friendlyError(
        FirebaseException(plugin: 'x', code: 'internal', message: '내부 오류'),
      ),
      '내부 오류',
    );
  });

  test('그 밖의 예외는 문자열 그대로', () {
    expect(friendlyError(Exception('boom')), contains('boom'));
  });
}
