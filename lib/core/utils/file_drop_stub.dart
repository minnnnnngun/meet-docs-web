import 'dart:async';

import 'file_drop.dart';

/// 브라우저 밖(테스트)에서는 끌어다 놓기가 없다.
FileDropTarget createFileDropTarget() => _NoDrop();

class _NoDrop implements FileDropTarget {
  @override
  Stream<bool> get hovering => const Stream.empty();
  @override
  Stream<PickedFile> get drops => const Stream.empty();
  @override
  void dispose() {}
}
