import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/features/processing/audio/audio_preparer.dart';

void main() {
  test('확장자로 Gemini에 보낼 MIME 타입을 정한다', () {
    expect(mimeTypeFor('a.mp3'), 'audio/mpeg');
    expect(mimeTypeFor('a.M4A'), 'audio/mp4');
    expect(mimeTypeFor('a.wav'), 'audio/wav');
    expect(mimeTypeFor('a.webm'), 'audio/webm');
    expect(mimeTypeFor('a.ogg'), 'audio/ogg');
    expect(mimeTypeFor('a.opus'), 'audio/ogg');
    expect(mimeTypeFor('a.aac'), 'audio/aac');
    expect(mimeTypeFor('a.mp4'), 'video/mp4');
  });

  test('AudioTooLongException 메시지', () {
    expect(const AudioTooLongException().message, '2시간 이하의 음성만 처리할 수 있습니다');
  });

  group('validateAudioFile', () {
    const mb = 1024 * 1024;
    test('150MB를 넘으면 크기 안내', () {
      expect(
        validateAudioFile('a.mp3', 151 * mb),
        '파일이 너무 큽니다 (151MB, 최대 150MB).',
      );
    });
    test('허용하지 않는 확장자면 형식 안내', () {
      expect(validateAudioFile('a.txt', mb), '지원하지 않는 파일 형식입니다');
    });
    test('빈 파일이면 안내', () {
      expect(validateAudioFile('a.mp3', 0), '빈 파일입니다');
    });
    test('정상이면 null', () {
      expect(validateAudioFile('회의.M4A', 150 * mb), isNull);
    });
  });
}
