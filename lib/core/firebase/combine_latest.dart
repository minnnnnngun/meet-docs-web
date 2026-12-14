import 'dart:async';

/// 두 스트림의 최신 값을 합친다. 둘 다 한 번 이상 값을 낸 뒤부터 내보낸다.
Stream<R> combineLatest2<A, B, R>(
  Stream<A> a,
  Stream<B> b,
  R Function(A a, B b) combine,
) {
  late StreamController<R> controller;
  StreamSubscription<A>? subA;
  StreamSubscription<B>? subB;
  A? lastA;
  B? lastB;
  var hasA = false, hasB = false;

  void emit() {
    if (!hasA || !hasB) return;
    try {
      controller.add(combine(lastA as A, lastB as B));
    } catch (e, st) {
      controller.addError(e, st);
    }
  }

  controller = StreamController<R>(
    onListen: () {
      subA = a.listen((v) {
        lastA = v;
        hasA = true;
        emit();
      }, onError: controller.addError);
      subB = b.listen((v) {
        lastB = v;
        hasB = true;
        emit();
      }, onError: controller.addError);
    },
    onCancel: () async {
      await subA?.cancel();
      await subB?.cancel();
    },
  );
  return controller.stream;
}

/// 여러 스트림의 최신 값을 목록으로 합친다. 모두 한 번 이상 낸 뒤부터 내보내고,
/// 빈 목록이면 빈 리스트를 바로 낸다.
Stream<List<T>> combineLatestList<T>(List<Stream<T>> streams) {
  if (streams.isEmpty) return Stream.value(<T>[]);
  late StreamController<List<T>> controller;
  final subs = <StreamSubscription<T>>[];
  final latest = List<T?>.filled(streams.length, null);
  final has = List<bool>.filled(streams.length, false);

  controller = StreamController<List<T>>(
    onListen: () {
      for (var i = 0; i < streams.length; i++) {
        subs.add(
          streams[i].listen((v) {
            latest[i] = v;
            has[i] = true;
            if (has.every((h) => h)) controller.add(List<T>.from(latest));
          }, onError: controller.addError),
        );
      }
    },
    onCancel: () => Future.wait(subs.map((s) => s.cancel())),
  );
  return controller.stream;
}

/// [source]가 새 값을 낼 때마다 [inner]로 만든 스트림으로 갈아탄다(이전 것은 끊는다).
Stream<R> switchMapStream<S, R>(
  Stream<S> source,
  Stream<R> Function(S value) inner,
) {
  late StreamController<R> controller;
  StreamSubscription<S>? outer;
  StreamSubscription<R>? current;

  controller = StreamController<R>(
    onListen: () {
      outer = source.listen((v) {
        current?.cancel();
        current = inner(v).listen(controller.add, onError: controller.addError);
      }, onError: controller.addError);
    },
    onCancel: () async {
      await current?.cancel();
      await outer?.cancel();
    },
  );
  return controller.stream;
}
