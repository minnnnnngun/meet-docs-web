import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'file_drop_stub.dart' if (dart.library.js_interop) 'file_drop_web.dart';
import 'picked_file.dart';

export 'picked_file.dart';

/// 브라우저 창에 파일을 끌어다 놓는 것을 알려 준다.
abstract class FileDropTarget {
  /// 파일을 끌고 창 위에 올라와 있는 동안 true.
  Stream<bool> get hovering;

  /// 놓은 파일(여러 개면 첫 번째).
  Stream<PickedFile> get drops;

  void dispose();
}

/// 홈 화면이 떠 있는 동안만 듣는다(화면을 떠나면 정리).
final fileDropProvider = Provider.autoDispose<FileDropTarget>((ref) {
  final target = createFileDropTarget();
  ref.onDispose(target.dispose);
  return target;
});
