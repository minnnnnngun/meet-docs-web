import 'dart:js_interop';

import 'package:web/web.dart' as web;

JSFunction? _handler;

/// 처리 중에는 탭을 닫거나 새로고침할 때 브라우저 확인 창을 띄운다.
void setLeaveGuard(bool enabled) {
  if (enabled && _handler == null) {
    _handler = ((web.Event e) {
      e.preventDefault();
      (e as web.BeforeUnloadEvent).returnValue = '';
    }).toJS;
    web.window.addEventListener('beforeunload', _handler);
  } else if (!enabled && _handler != null) {
    web.window.removeEventListener('beforeunload', _handler);
    _handler = null;
  }
}
