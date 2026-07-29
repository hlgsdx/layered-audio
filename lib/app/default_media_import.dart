export 'default_media_import_stub.dart'
    if (dart.library.io) 'default_media_import_native.dart'
    if (dart.library.js_interop) 'default_media_import_web.dart';
