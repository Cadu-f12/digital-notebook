import 'package:shared_preferences/shared_preferences.dart';

abstract interface class ApprovalPreferences {
  Future<String?> read(String uid);
  Future<void> save(String uid, String employeeId);
}

class LocalApprovalPreferences implements ApprovalPreferences {
  LocalApprovalPreferences(this._preferences);

  final SharedPreferencesAsync _preferences;

  // An empty association records a revoked approval without granting access.
  String _key(String uid) => 'authentication.approval.$uid';

  @override
  Future<String?> read(String uid) => _preferences.getString(_key(uid));

  @override
  Future<void> save(String uid, String employeeId) =>
      _preferences.setString(_key(uid), employeeId);
}
