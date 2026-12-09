// Selects a platform-specific SQLite factory without importing native FFI
// libraries into the browser build.
export 'database_bootstrap_native.dart'
    if (dart.library.js_interop) 'database_bootstrap_web.dart';
