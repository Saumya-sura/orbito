export 'vault_platform_stub.dart'
    if (dart.library.js_interop) 'vault_platform_web.dart'
    if (dart.library.io) 'vault_platform_io.dart';
