import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/features/processing/audio/wav_encoder.dart';

void main() {
  String ascii(Uint8List b, int start, int len) =>
      String.fromCharCodes(b.sublist(start, start + len));

  test('16kHz 모노 16bit WAV 헤더와 데이터 크기를 쓴다', () {
    final wav = encodeWav16(Float32List(100), 16000);
    final view = ByteData.sublistView(wav);

    expect(ascii(wav, 0, 4), 'RIFF');
    expect(ascii(wav, 8, 4), 'WAVE');
    expect(ascii(wav, 12, 4), 'fmt ');
    expect(view.getUint16(20, Endian.little), 1); // PCM
    expect(view.getUint16(22, Endian.little), 1); // 채널
    expect(view.getUint32(24, Endian.little), 16000);
    expect(view.getUint16(34, Endian.little), 16);
    expect(ascii(wav, 36, 4), 'data');
    expect(view.getUint32(40, Endian.little), 200);
    expect(view.getUint32(4, Endian.little), 36 + 200);
    expect(wav.length, 44 + 200);
  });

  test('범위를 넘는 샘플은 잘라낸다', () {
    final wav = encodeWav16(Float32List.fromList([1.5, -1.5, 0]), 16000);
    final view = ByteData.sublistView(wav);
    expect(view.getInt16(44, Endian.little), 32767);
    expect(view.getInt16(46, Endian.little), -32768);
    expect(view.getInt16(48, Endian.little), 0);
  });
}
