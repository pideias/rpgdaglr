import 'dart:js_interop';

import 'package:web/web.dart' as web;

JSFunction? _contextMenuListener;

void registerTokenContextMenuHandler(bool Function() shouldSuppress) {
  unregisterTokenContextMenuHandler();
  _contextMenuListener = ((web.Event event) {
    if (shouldSuppress()) event.preventDefault();
  }).toJS;
  web.document.addEventListener('contextmenu', _contextMenuListener);
}

void unregisterTokenContextMenuHandler() {
  if (_contextMenuListener != null) {
    web.document.removeEventListener('contextmenu', _contextMenuListener);
    _contextMenuListener = null;
  }
}
