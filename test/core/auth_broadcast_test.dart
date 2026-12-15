import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/core/utils/auth_broadcast.dart';

void main() {
  test('알림 채널은 지켜보는 화면이 없어도 닫히지 않고 같은 것을 쓴다', () async {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final first = c.read(authBroadcastProvider);
    await Future<void>.delayed(Duration.zero);
    expect(identical(c.read(authBroadcastProvider), first), isTrue);
  });
}
