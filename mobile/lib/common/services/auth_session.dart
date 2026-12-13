import 'package:shared_preferences/shared_preferences.dart';

class AuthSession {
  static const String _loggedInKey = 'is_logged_in';
  static const String _residentIdKey = 'resident_id';
  static const String _accountIdKey = 'account_id';

  static Future<void> save({
    required String residentId,
    required String accountId,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_loggedInKey, true);
    await prefs.setString(_residentIdKey, residentId);
    await prefs.setString(_accountIdKey, accountId);
  }

  static Future<bool> isLoggedIn() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_loggedInKey) ?? false;
  }

  static Future<String> getResidentId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_residentIdKey) ?? 'Res1';
  }

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_loggedInKey);
    await prefs.remove(_residentIdKey);
    await prefs.remove(_accountIdKey);
  }
}
