import 'package:laqta/features/settings/legal_open_stub.dart'
    if (dart.library.io) 'package:laqta/features/settings/legal_open_io.dart'
    if (dart.library.js_interop) 'package:laqta/features/settings/legal_open_web.dart'
    as impl;

/// Opens a same-origin legal page (`/privacy-policy`) or a mailto link.
Future<void> openLegalUrl(String pathOrMailto) {
  final target = pathOrMailto.contains(':')
      ? pathOrMailto
      : Uri.base.resolve(pathOrMailto).toString();
  return impl.openExternal(target);
}
