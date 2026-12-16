// v2 (2026-12-16): 새 파일. 브라우저 WebCodecs(AudioEncoder)로 모노 음성을 Opus로
// 압축한다. 지원하지 않는 브라우저이거나 도중에 실패하면 null을 돌려주고,
// 부르는 쪽은 예전처럼 WAV로 보낸다.
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'ogg_opus_muxer.dart';

/// Gemini는 음성을 16Kbps 수준으로 낮춰 처리하므로 24Kbps면 정확도 손실이 없다.
const opusBitrate = 24000;

@JS('AudioEncoder')
extension type _AudioEncoder._(JSObject _) implements JSObject {
  external factory _AudioEncoder(_EncoderInit init);
  external static JSPromise<_SupportResult> isConfigSupported(
    _EncoderConfig config,
  );
  external void configure(_EncoderConfig config);
  external void encode(_AudioData data);
  external JSPromise<JSAny?> flush();
  external void close();
}

extension type _EncoderInit._(JSObject _) implements JSObject {
  external factory _EncoderInit({JSFunction output, JSFunction error});
}

extension type _EncoderConfig._(JSObject _) implements JSObject {
  external factory _EncoderConfig({
    String codec,
    int sampleRate,
    int numberOfChannels,
    int bitrate,
  });
}

extension type _SupportResult._(JSObject _) implements JSObject {
  external bool get supported;
}

@JS('AudioData')
extension type _AudioData._(JSObject _) implements JSObject {
  external factory _AudioData(_AudioDataInit init);
  external void close();
}

extension type _AudioDataInit._(JSObject _) implements JSObject {
  external factory _AudioDataInit({
    String format,
    int sampleRate,
    int numberOfFrames,
    int numberOfChannels,
    int timestamp,
    JSFloat32Array data,
  });
}

extension type _EncodedChunk._(JSObject _) implements JSObject {
  external int get byteLength;

  /// 마이크로초. 브라우저에 따라 없을 수 있다.
  external int? get duration;
  external void copyTo(JSUint8Array destination);
}

/// [mono]를 Ogg Opus 파일 바이트로. 이 브라우저에서 못 하면 null.
Future<Uint8List?> encodeOggOpus(Float32List mono, int sampleRate) async {
  if (mono.isEmpty || !globalContext.has('AudioEncoder')) return null;
  final config = _EncoderConfig(
    codec: 'opus',
    sampleRate: sampleRate,
    numberOfChannels: 1,
    bitrate: opusBitrate,
  );
  try {
    final support = await _AudioEncoder.isConfigSupported(config).toDart;
    if (!support.supported) return null;
  } catch (_) {
    return null;
  }

  final packets = <Uint8List>[];
  final durations = <int>[];
  int? preSkip;
  Object? failure;

  void onOutput(_EncodedChunk chunk, JSObject? meta) {
    final js = JSUint8Array.withLength(chunk.byteLength);
    chunk.copyTo(js);
    packets.add(js.toDart);
    final us = chunk.duration;
    durations.add(us == null || us <= 0 ? 960 : (us * 48 / 1000).round());
    preSkip ??= _preSkipFrom(meta);
  }

  final encoder = _AudioEncoder(
    _EncoderInit(
      output: onOutput.toJS,
      error: ((JSAny? e) {
        failure = e ?? 'encode error';
      }).toJS,
    ),
  );
  try {
    encoder.configure(config);
    // 1초씩 넣는다.
    for (var off = 0; off < mono.length; off += sampleRate) {
      final end = off + sampleRate < mono.length
          ? off + sampleRate
          : mono.length;
      final data = _AudioData(
        _AudioDataInit(
          format: 'f32',
          sampleRate: sampleRate,
          numberOfFrames: end - off,
          numberOfChannels: 1,
          timestamp: off * 1000000 ~/ sampleRate,
          data: Float32List.sublistView(mono, off, end).toJS,
        ),
      );
      encoder.encode(data);
      data.close();
    }
    await encoder.flush().toDart;
  } catch (_) {
    return null;
  } finally {
    try {
      encoder.close();
    } catch (_) {}
  }
  if (failure != null || packets.isEmpty) return null;
  return muxOggOpus(
    packets,
    durations,
    inputSampleRate: sampleRate,
    totalSamples: mono.length,
    preSkip: preSkip ?? defaultOpusPreSkip,
  );
}

/// 인코더가 알려 준 OpusHead에서 pre-skip(앞부분 지연)을 읽는다.
int? _preSkipFrom(JSObject? meta) {
  if (meta == null || meta.isUndefinedOrNull) return null;
  try {
    final config = meta.getProperty<JSAny?>('decoderConfig'.toJS);
    if (config == null || config.isUndefinedOrNull) return null;
    final desc = (config as JSObject).getProperty<JSAny?>('description'.toJS);
    if (desc == null || desc.isUndefinedOrNull) return null;
    final Uint8List bytes;
    if (desc.isA<JSArrayBuffer>()) {
      bytes = (desc as JSArrayBuffer).toDart.asUint8List();
    } else if (desc.isA<JSUint8Array>()) {
      bytes = (desc as JSUint8Array).toDart;
    } else {
      return null;
    }
    // "OpusHead" 다음 2바이트 뒤(10~11번째)가 pre-skip.
    if (bytes.length < 12 ||
        String.fromCharCodes(bytes.sublist(0, 8)) != 'OpusHead') {
      return null;
    }
    return bytes[10] | (bytes[11] << 8);
  } catch (_) {
    return null;
  }
}
