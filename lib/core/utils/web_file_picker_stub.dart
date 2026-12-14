import 'picked_file.dart';

/// 브라우저 밖(테스트)에서는 파일 선택이 없다.
Future<PickedFile?> pickFile(List<String> extensions) async => null;
