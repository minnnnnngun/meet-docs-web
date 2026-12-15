import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'audio_cache.dart';

AudioCache createAudioCache() => IndexedDbAudioCache();

extension type _Entry._(JSObject _) implements JSObject {
  external factory _Entry({JSUint8Array bytes, String fileName});
  external JSUint8Array get bytes;
  external String get fileName;
}

extension type _Meta._(JSObject _) implements JSObject {
  external factory _Meta({double savedAt});
  external double get savedAt;
}

/// IndexedDB 보관. 음성(audio)과 저장 시각(meta)을 따로 두어,
/// 오래된 것을 정리할 때 큰 음성 데이터를 읽지 않는다.
class IndexedDbAudioCache implements AudioCache {
  IndexedDbAudioCache({this.dbName = 'meetdocs-audio'});

  final String dbName;
  static const _audio = 'audio';
  static const _meta = 'meta';
  Future<web.IDBDatabase>? _db;

  Future<web.IDBDatabase> _open() => _db ??= () {
    final done = Completer<web.IDBDatabase>();
    final req = web.window.indexedDB.open(dbName, 1);
    req.onupgradeneeded = ((web.Event _) {
      final db = req.result! as web.IDBDatabase;
      db.createObjectStore(_audio);
      db.createObjectStore(_meta);
    }).toJS;
    req.onsuccess = ((web.Event _) {
      done.complete(req.result! as web.IDBDatabase);
    }).toJS;
    req.onerror = ((web.Event _) {
      done.completeError(StateError('브라우저 저장소를 열지 못했습니다'));
    }).toJS;
    return done.future;
  }();

  Future<web.IDBTransaction> _tx(String mode) async =>
      (await _open()).transaction([_audio.toJS, _meta.toJS].toJS, mode);

  static Future<JSAny?> _result(web.IDBRequest req) {
    final done = Completer<JSAny?>();
    req.onsuccess = ((web.Event _) => done.complete(req.result)).toJS;
    req.onerror = ((web.Event _) {
      done.completeError(StateError('브라우저 저장소 작업에 실패했습니다'));
    }).toJS;
    return done.future;
  }

  @override
  Future<void> put(String meetingId, Uint8List bytes, String fileName) async {
    final tx = await _tx('readwrite');
    await _result(
      tx
          .objectStore(_audio)
          .put(_Entry(bytes: bytes.toJS, fileName: fileName), meetingId.toJS),
    );
    await _result(
      tx
          .objectStore(_meta)
          .put(
            _Meta(savedAt: DateTime.now().millisecondsSinceEpoch.toDouble()),
            meetingId.toJS,
          ),
    );
  }

  @override
  Future<CachedAudio?> get(String meetingId) async {
    final tx = await _tx('readonly');
    final value = await _result(tx.objectStore(_audio).get(meetingId.toJS));
    if (value == null || value.isUndefinedOrNull) return null;
    final entry = value as _Entry;
    return CachedAudio(entry.bytes.toDart, entry.fileName);
  }

  @override
  Future<bool> has(String meetingId) async {
    final tx = await _tx('readonly');
    final n = await _result(tx.objectStore(_meta).count(meetingId.toJS));
    return n != null && (n as JSNumber).toDartInt > 0;
  }

  @override
  Future<void> remove(String meetingId) async {
    final tx = await _tx('readwrite');
    await _result(tx.objectStore(_audio).delete(meetingId.toJS));
    await _result(tx.objectStore(_meta).delete(meetingId.toJS));
  }

  @override
  Future<void> prune(Duration maxAge) async {
    final cutoff = DateTime.now().subtract(maxAge).millisecondsSinceEpoch;
    final tx = await _tx('readonly');
    final keys =
        (await _result(tx.objectStore(_meta).getAllKeys())) as JSArray<JSAny?>;
    final old = <String>[];
    for (final k in keys.toDart) {
      final id = (k as JSString).toDart;
      final m = await _result(
        (await _tx('readonly')).objectStore(_meta).get(k),
      );
      if (m == null || (m as _Meta).savedAt < cutoff) old.add(id);
    }
    for (final id in old) {
      await remove(id);
    }
  }

  @override
  Future<void> clear() async {
    final tx = await _tx('readwrite');
    await _result(tx.objectStore(_audio).clear());
    await _result(tx.objectStore(_meta).clear());
  }
}
