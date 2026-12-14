import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/features/processing/ai/errors.dart';
import 'package:meet_docs_web/features/recording/audio_recorder.dart';
import 'package:meet_docs_web/features/recording/recording_dialog.dart';

class _FakeRecorder implements AudioRecorder {
  _FakeRecorder({this.startError});
  final Object? startError;
  bool started = false, cancelled = false;

  @override
  Future<void> start() async {
    if (startError != null) throw startError!;
    started = true;
  }

  @override
  Future<RecordedAudio> stop() async =>
      RecordedAudio(Uint8List.fromList([1, 2, 3]), 'webm');

  @override
  Future<void> cancel() async => cancelled = true;
}

Future<RecordedAudio?> _open(WidgetTester tester, _FakeRecorder rec) async {
  RecordedAudio? result;
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        audioRecorderProvider.overrideWith(
          (ref) =>
              () => rec,
        ),
      ],
      child: MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await showRecordingDialog(context),
            child: const Text('열기'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('열기'));
  await tester.pump();
  await tester.pump();
  return result;
}

void main() {
  testWidgets('녹음 중에는 경과 시간을 보여 주고, 끝내면 녹음을 돌려준다', (tester) async {
    final rec = _FakeRecorder();
    RecordedAudio? got;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          audioRecorderProvider.overrideWith(
            (ref) =>
                () => rec,
          ),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async => got = await showRecordingDialog(context),
              child: const Text('열기'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('열기'));
    await tester.pump();
    await tester.pump();
    expect(rec.started, isTrue);
    expect(find.text('00:00'), findsOneWidget);

    await tester.pump(const Duration(seconds: 3));
    expect(find.text('00:03'), findsOneWidget);

    await tester.tap(find.text('녹음 끝내기'));
    await tester.pumpAndSettle();
    expect(got?.bytes, [1, 2, 3]);
    expect(got?.extension, 'webm');
  });

  testWidgets('취소하면 녹음을 버린다', (tester) async {
    final rec = _FakeRecorder();
    await _open(tester, rec);
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(rec.cancelled, isTrue);
  });

  testWidgets('마이크를 쓸 수 없으면 이유를 보여 준다', (tester) async {
    await _open(
      tester,
      _FakeRecorder(startError: const UserFacingException('마이크 권한이 필요합니다')),
    );
    expect(find.text('마이크 권한이 필요합니다'), findsOneWidget);
    expect(find.text('녹음 끝내기'), findsNothing);
  });

  test('녹음 파일 이름은 날짜·시각으로 만든다', () {
    expect(
      recordingFileName(DateTime(2026, 12, 14, 9, 5), 'webm'),
      '회의 녹음 2026-12-14 09-05.webm',
    );
  });
}
