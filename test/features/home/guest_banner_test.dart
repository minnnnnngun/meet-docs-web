import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/features/auth/provider/auth_provider.dart';
import 'package:meet_docs_web/features/home/view/guest_banner.dart';

Widget _host(int? remaining) => ProviderScope(
  overrides: [
    guestRemainingProvider.overrideWith((ref) => Stream.value(remaining)),
  ],
  child: const MaterialApp(home: Scaffold(body: GuestBanner())),
);

void main() {
  testWidgets('게스트에게는 체험 모드와 오늘 남은 횟수를 보여 준다', (tester) async {
    await tester.pumpWidget(_host(2));
    await tester.pump();
    expect(find.textContaining('체험 모드'), findsOneWidget);
    expect(find.textContaining('오늘 2건 남음'), findsOneWidget);
  });

  testWidgets('다 쓰면 내일 다시 이용하라고 알려 준다', (tester) async {
    await tester.pumpWidget(_host(0));
    await tester.pump();
    expect(find.textContaining('내일'), findsOneWidget);
  });

  testWidgets('팀원에게는 아무것도 보이지 않는다', (tester) async {
    await tester.pumpWidget(_host(null));
    await tester.pump();
    expect(find.textContaining('체험 모드'), findsNothing);
  });
}
