import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'file_drop.dart';

FileDropTarget createFileDropTarget() => _WebDrop();

class _WebDrop implements FileDropTarget {
  _WebDrop() {
    final doc = web.document;
    _subs.addAll([
      const web.EventStreamProvider<web.DragEvent>(
        'dragenter',
      ).forTarget(doc).listen((e) {
        if (!_hasFiles(e)) return;
        e.preventDefault();
        _depth++;
        _hover.add(true);
      }),
      const web.EventStreamProvider<web.DragEvent>(
        'dragover',
      ).forTarget(doc).listen((e) {
        if (!_hasFiles(e)) return;
        // 기본 동작(파일을 새 탭으로 열기)을 막아야 drop이 온다.
        e.preventDefault();
        e.dataTransfer?.dropEffect = 'copy';
      }),
      const web.EventStreamProvider<web.DragEvent>(
        'dragleave',
      ).forTarget(doc).listen((e) {
        if (!_hasFiles(e)) return;
        _depth = (_depth - 1).clamp(0, 1 << 20);
        if (_depth == 0) _hover.add(false);
      }),
      const web.EventStreamProvider<web.DragEvent>(
        'drop',
      ).forTarget(doc).listen((e) {
        if (!_hasFiles(e)) return;
        e.preventDefault();
        _depth = 0;
        _hover.add(false);
        final file = e.dataTransfer?.files.item(0);
        if (file != null) _read(file);
      }),
    ]);
  }

  final _hover = StreamController<bool>.broadcast();
  final _drops = StreamController<PickedFile>.broadcast();
  final _subs = <StreamSubscription<web.DragEvent>>[];
  int _depth = 0;

  static bool _hasFiles(web.DragEvent e) {
    final types = e.dataTransfer?.types.toDart ?? const [];
    return types.any((t) => t.toDart == 'Files');
  }

  void _read(web.File file) {
    final reader = web.FileReader();
    web.EventStreamProviders.loadEvent.forTarget(reader).listen((_) {
      final result = reader.result;
      if (result == null) return;
      _drops.add(
        PickedFile((result as JSArrayBuffer).toDart.asUint8List(), file.name),
      );
    });
    reader.readAsArrayBuffer(file);
  }

  @override
  Stream<bool> get hovering => _hover.stream;

  @override
  Stream<PickedFile> get drops => _drops.stream;

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _hover.close();
    _drops.close();
  }
}
