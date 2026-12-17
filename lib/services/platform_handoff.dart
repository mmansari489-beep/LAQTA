export 'package:laqta/services/platform_handoff_stub.dart'
    if (dart.library.io) 'package:laqta/services/platform_handoff_io.dart'
    if (dart.library.js_interop) 'package:laqta/services/platform_handoff_web.dart';
