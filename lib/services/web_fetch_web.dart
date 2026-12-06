import 'dart:js_interop';
import 'dart:js_interop_unsafe';

@JS('fetch')
external JSPromise<JSAny?> _jsFetch(JSString url, [JSObject? options]);

Future<bool> sendSilentNoCorsGet(String url) async {
  try {
    final options = JSObject();
    options['mode'] = 'no-cors'.toJS;
    await _jsFetch(url.toJS, options).toDart;
    return true;
  } catch (_) {
    return false;
  }
}
