import 'package:shared_preferences/shared_preferences.dart';

abstract interface class EmailPreferences {
  Future<String?> read();
  Future<void> save(String? email);
}

class SharedEmailPreferences implements EmailPreferences {
  const SharedEmailPreferences();
  static const _key = 'movielog.remembered_email';

  @override
  Future<String?> read() => SharedPreferencesAsync().getString(_key);

  @override
  Future<void> save(String? email) {
    final preferences = SharedPreferencesAsync();
    return email == null
        ? preferences.remove(_key)
        : preferences.setString(_key, email);
  }
}
