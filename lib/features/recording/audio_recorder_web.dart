// v2 (2026-12-16): 녹음을 모노·32Kbps로 받는다(기본값보다 파일이 몇 배 작다).
//   음성 인식에는 충분한 음질이고, 처리할 때 디코딩·보관·전송이 빨라진다.
import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import '../processing/ai/errors.dart';
import 'audio_recorder.dart';

AudioRecorder createAudioRecorder() => WebAudioRecorder();

/// 녹음 비트레이트. 말소리 인식에는 32Kbps 모노면 충분하다.
const recordingBitsPerSecond = 32000;

/// 브라우저 MediaRecorder 녹음. 1초마다 조각을 모아 두고 멈추면 합친다.
class WebAudioRecorder implements AudioRecorder {
  web.MediaStream? _stream;
  web.MediaRecorder? _recorder;
  final _parts = <web.Blob>[];
  String _mime = 'audio/webm';

  static const _candidates = [
    ('audio/webm;codecs=opus', 'webm'),
    ('audio/webm', 'webm'),
    ('audio/mp4', 'm4a'),
    ('audio/ogg;codecs=opus', 'ogg'),
  ];

  @override
  Future<void> start() async {
    final devices = web.window.navigator.mediaDevices;
    try {
      // 모노로 받는다. 지원하지 않는 브라우저는 이 조건을 무시하고 그냥 녹음한다.
      _stream = await devices
          .getUserMedia(
            web.MediaStreamConstraints(audio: {'channelCount': 1}.jsify()!),
          )
          .toDart;
    } catch (_) {
      throw const UserFacingException(
        '마이크를 쓸 수 없습니다. 브라우저 주소창의 권한 설정에서 마이크를 허용해 주세요',
      );
    }
    final supported = _candidates.where(
      (c) => web.MediaRecorder.isTypeSupported(c.$1),
    );
    _mime = supported.isEmpty ? '' : supported.first.$1;
    final options =
        <String, Object>{
              'audioBitsPerSecond': recordingBitsPerSecond,
              if (_mime.isNotEmpty) 'mimeType': _mime,
            }.jsify()!
            as web.MediaRecorderOptions;
    final recorder = web.MediaRecorder(_stream!, options);
    recorder.ondataavailable = ((web.BlobEvent e) {
      if (e.data.size > 0) _parts.add(e.data);
    }).toJS;
    recorder.start(1000);
    _recorder = recorder;
  }

  @override
  Future<RecordedAudio> stop() async {
    final recorder = _recorder!;
    final stopped = Completer<void>();
    recorder.onstop = ((web.Event _) => stopped.complete()).toJS;
    recorder.stop();
    await stopped.future;
    _release();
    final type = recorder.mimeType.isNotEmpty ? recorder.mimeType : _mime;
    final blob = web.Blob(_parts.toJS, web.BlobPropertyBag(type: type));
    final buffer = await blob.arrayBuffer().toDart;
    final ext = _candidates
        .firstWhere(
          (c) => type.startsWith(c.$1.split(';').first),
          orElse: () => ('', 'webm'),
        )
        .$2;
    return RecordedAudio(buffer.toDart.asUint8List(), ext);
  }

  @override
  Future<void> cancel() async {
    if (_recorder?.state == 'recording') _recorder!.stop();
    _release();
    _parts.clear();
  }

  void _release() {
    final tracks = _stream?.getTracks().toDart ?? const [];
    for (final t in tracks) {
      t.stop();
    }
    _stream = null;
  }
}
