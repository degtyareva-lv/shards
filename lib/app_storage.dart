import 'app_storage_memory.dart'
    if (dart.library.js_interop) 'app_storage_web.dart' as platform;

abstract final class AppStorage {
  static String? read(String key) => platform.read(key);

  static void write(String key, String value) => platform.write(key, value);

  static void remove(String key) => platform.remove(key);
}