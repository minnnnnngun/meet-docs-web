import 'dart:typed_data';

/// 모노 float 샘플(-1~1)을 PCM 16bit WAV 바이트로 만든다.
Uint8List encodeWav16(Float32List monoSamples, int sampleRate) {
  final dataSize = monoSamples.length * 2;
  final out = ByteData(44 + dataSize);
  void ascii(int offset, String s) {
    for (var i = 0; i < s.length; i++) {
      out.setUint8(offset + i, s.codeUnitAt(i));
    }
  }

  ascii(0, 'RIFF');
  out.setUint32(4, 36 + dataSize, Endian.little);
  ascii(8, 'WAVE');
  ascii(12, 'fmt ');
  out.setUint32(16, 16, Endian.little); // fmt 청크 크기
  out.setUint16(20, 1, Endian.little); // PCM
  out.setUint16(22, 1, Endian.little); // 모노
  out.setUint32(24, sampleRate, Endian.little);
  out.setUint32(28, sampleRate * 2, Endian.little); // byte rate
  out.setUint16(32, 2, Endian.little); // block align
  out.setUint16(34, 16, Endian.little); // bits per sample
  ascii(36, 'data');
  out.setUint32(40, dataSize, Endian.little);

  for (var i = 0; i < monoSamples.length; i++) {
    final s = monoSamples[i].clamp(-1.0, 1.0);
    final v = s < 0 ? (s * 32768).round() : (s * 32767).round();
    out.setInt16(44 + i * 2, v.clamp(-32768, 32767), Endian.little);
  }
  return out.buffer.asUint8List();
}
