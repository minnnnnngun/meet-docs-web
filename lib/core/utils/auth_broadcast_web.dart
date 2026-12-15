import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'auth_broadcast.dart';

AuthBroadcast createAuthBroadcast() => _WebBroadcast();

class _WebBroadcast implements AuthBroadcast {
  _WebBroadcast() {
    _channel.onmessage = ((web.MessageEvent e) {
      final data = e.data;
      if (data != null && data.isA<JSString>()) {
        final text = (data as JSString).toDart;
        if (text.startsWith(_prefix)) {
          _resets.add(text.substring(_prefix.length));
        }
      }
    }).toJS;
  }

  static const _prefix = 'password-reset:';
  final _channel = web.BroadcastChannel('meetdocs-auth');
  final _resets = StreamController<String>.broadcast();

  @override
  Stream<String> get passwordResets => _resets.stream;

  @override
  void announcePasswordReset(String email) =>
      _channel.postMessage('$_prefix$email'.toJS);

  @override
  void dispose() {
    _channel.close();
    _resets.close();
  }
}
