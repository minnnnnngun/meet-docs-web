import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'audio_cache_stub.dart'
    if (dart.library.js_interop) 'audio_cache_idb.dart';

/// 처리 중인 음성을 이 브라우저에 잠시 보관한다. 처리가 실패하거나 중단돼도
/// 파일을 다시 올리지 않고 다시 처리할 수 있게 한다(성공하면 지운다).
class CachedAudio {
  const CachedAudio(this.bytes, this.fileName);
  final Uint8List bytes;
  final String fileName;
}

abstract class AudioCache {
  Future<void> put(String meetingId, Uint8List bytes, String fileName);
  Future<CachedAudio?> get(String meetingId);
  Future<bool> has(String meetingId);
  Future<void> remove(String meetingId);

  /// [maxAge]보다 오래된 음성을 지운다.
  Future<void> prune(Duration maxAge);

  /// 전부 지운다(로그아웃할 때).
  Future<void> clear();
}

/// 메모리 보관(테스트·브라우저 저장소를 못 쓸 때).
class MemoryAudioCache implements AudioCache {
  MemoryAudioCache({DateTime Function()? now}) : _now = now ?? DateTime.now;

  final DateTime Function() _now;
  final _items = <String, (CachedAudio, DateTime)>{};

  @override
  Future<void> put(String meetingId, Uint8List bytes, String fileName) async =>
      _items[meetingId] = (CachedAudio(bytes, fileName), _now());

  @override
  Future<CachedAudio?> get(String meetingId) async => _items[meetingId]?.$1;

  @override
  Future<bool> has(String meetingId) async => _items.containsKey(meetingId);

  @override
  Future<void> remove(String meetingId) async => _items.remove(meetingId);

  @override
  Future<void> prune(Duration maxAge) async {
    final cutoff = _now().subtract(maxAge);
    _items.removeWhere((_, v) => v.$2.isBefore(cutoff));
  }

  @override
  Future<void> clear() async => _items.clear();
}

final audioCacheProvider = Provider<AudioCache>((ref) => createAudioCache());
