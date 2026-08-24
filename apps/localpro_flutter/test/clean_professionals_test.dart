import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Clean local professional session storage', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('localpro_session_registered_workers');
    await prefs.remove('localpro_session_worker_registration_state');
    await prefs.remove('localpro_session_user_role');
    await prefs.remove('localpro_session_last_user_id');
    expect(prefs.getString('localpro_session_user_role'), null);
  });
}
