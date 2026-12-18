import 'dart:js_interop';
import 'dart:js_interop_unsafe';

Future<void> openExternal(String url) async {
  try {
    globalContext.callMethod(
      'open'.toJS,
      url.toJS,
      '_blank'.toJS,
      'noopener,noreferrer'.toJS,
    );
  } on Object {
    // The address is still shown on the page.
  }
}
