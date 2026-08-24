import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Service for persisting session data, selected role, active bottom navigation tab,
/// and splash completion state across app reloads and user re-logins.
class SessionPersistenceService {
  static const String _keyCurrentTab = 'localpro_session_current_tab';
  static const String _keyUserRole = 'localpro_session_user_role';
  static const String _keyHasSeenSplash = 'localpro_session_has_seen_splash';
  static const String _keyLastUserId = 'localpro_session_last_user_id';

  static SessionPersistenceService? _instance;
  static SessionPersistenceService get instance => _instance ??= SessionPersistenceService._();

  SessionPersistenceService._();

  /// Save current navigation tab index
  Future<void> saveCurrentTab(int tabIndex) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_keyCurrentTab, tabIndex);
    } catch (e) {
      debugPrint('Error saving current tab to SharedPreferences: $e');
    }
  }

  /// Get last saved navigation tab index
  Future<int> getCurrentTab({int defaultValue = 0}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getInt(_keyCurrentTab) ?? defaultValue;
    } catch (e) {
      debugPrint('Error loading current tab from SharedPreferences: $e');
      return defaultValue;
    }
  }

  /// Save active user role string ('customer' or 'professional')
  Future<void> saveUserRole(String role) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyUserRole, role);
    } catch (e) {
      debugPrint('Error saving user role to SharedPreferences: $e');
    }
  }

  /// Get last saved user role string
  Future<String?> getUserRole() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_keyUserRole);
    } catch (e) {
      debugPrint('Error loading user role from SharedPreferences: $e');
      return null;
    }
  }

  /// Mark splash screen as completed during app lifetime
  Future<void> saveHasSeenSplash(bool hasSeen) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keyHasSeenSplash, hasSeen);
    } catch (e) {
      debugPrint('Error saving splash state to SharedPreferences: $e');
    }
  }

  /// Get whether splash screen has already been seen
  Future<bool> getHasSeenSplash() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_keyHasSeenSplash) ?? false;
    } catch (e) {
      debugPrint('Error loading splash state from SharedPreferences: $e');
      return false;
    }
  }

  /// Save active user ID to associate session tab with specific user
  Future<void> saveLastUserId(String userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyLastUserId, userId);
    } catch (e) {
      debugPrint('Error saving last user ID: $e');
    }
  }

  /// Get last logged-in user ID
  Future<String?> getLastUserId() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_keyLastUserId);
    } catch (e) {
      debugPrint('Error loading last user ID: $e');
      return null;
    }
  }

  static const String _keyIsLoggedIn = 'localpro_session_is_logged_in';

  /// Save active user login state
  Future<void> saveIsLoggedIn(bool isLoggedIn) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keyIsLoggedIn, isLoggedIn);
    } catch (e) {
      debugPrint('Error saving login state to SharedPreferences: $e');
    }
  }

  /// Get saved login state
  Future<bool> getIsLoggedIn() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_keyIsLoggedIn) ?? false;
    } catch (e) {
      debugPrint('Error loading login state from SharedPreferences: $e');
      return false;
    }
  }

  /// Clear session navigation state on explicit user logout
  Future<void> clearSessionData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keyIsLoggedIn, false);
      await prefs.remove(_keyCurrentTab);
      await prefs.remove(_keyUserRole);
      await prefs.remove(_keyLastUserId);
    } catch (e) {
      debugPrint('Error clearing session data: $e');
    }
  }

  /// Save user profile fields (name, age, dob, email, phone, location) locally by UID
  Future<void> saveUserProfileFields({
    required String uid,
    String? name,
    String? age,
    String? dob,
    String? email,
    String? phone,
    String? location,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('localpro_session_last_user_id', uid);
      if (name != null && name.trim().isNotEmpty) await prefs.setString('profile_name_$uid', name.trim());
      if (age != null && age.trim().isNotEmpty) await prefs.setString('profile_age_$uid', age.trim());
      if (dob != null && dob.trim().isNotEmpty) await prefs.setString('profile_dob_$uid', dob.trim());
      if (email != null && email.trim().isNotEmpty) await prefs.setString('user_email_$uid', email.trim().toLowerCase());
      if (phone != null && phone.trim().isNotEmpty) await prefs.setString('profile_phone_$uid', phone.trim());
      if (location != null && location.trim().isNotEmpty) {
        await prefs.setString('profile_location_$uid', location.trim());
        await prefs.setString('global_last_saved_location', location.trim());
      }
    } catch (e) {
      debugPrint('Error saving user profile fields to SharedPreferences: $e');
    }
  }

  /// Get locally saved user profile fields by UID
  Future<Map<String, String>> getUserProfileFields(String uid) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final effectiveUid = uid.isNotEmpty && uid != 'guest' ? uid : (prefs.getString('localpro_session_last_user_id') ?? 'guest');
      String loc = prefs.getString('profile_location_$effectiveUid') ?? '';
      if (loc.isEmpty) {
        loc = prefs.getString('global_last_saved_location') ?? '';
      }
      return {
        'uid': effectiveUid,
        'name': prefs.getString('profile_name_$effectiveUid') ?? '',
        'age': prefs.getString('profile_age_$effectiveUid') ?? '',
        'dob': prefs.getString('profile_dob_$effectiveUid') ?? '',
        'email': prefs.getString('user_email_$effectiveUid') ?? '',
        'phone': prefs.getString('profile_phone_$effectiveUid') ?? '',
        'location': loc,
      };
    } catch (e) {
      debugPrint('Error loading user profile fields from SharedPreferences: $e');
      return {};
    }
  }

  /// Save an address locally in SharedPreferences
  Future<String> saveUserAddressLocally({
    required String uid,
    required String label,
    required String fullAddress,
    String? addressId,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = 'saved_addresses_$uid';
      final raw = prefs.getString(key);
      List<dynamic> list = raw != null ? jsonDecode(raw) : [];

      final id = addressId ?? 'addr_${DateTime.now().millisecondsSinceEpoch}';
      final newAddr = {
        'id': id,
        'label': label,
        'fullAddress': fullAddress,
        'createdAt': DateTime.now().toIso8601String(),
      };

      list.removeWhere((item) => item['id'] == id);
      list.insert(0, newAddr);

      await prefs.setString(key, jsonEncode(list));
      return id;
    } catch (e) {
      debugPrint('Error saving address locally: $e');
      return 'addr_${DateTime.now().millisecondsSinceEpoch}';
    }
  }

  /// Get locally saved addresses for a user
  Future<List<Map<String, dynamic>>> getUserAddressesLocally(String uid) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = 'saved_addresses_$uid';
      final raw = prefs.getString(key);
      if (raw == null) return [];
      final list = jsonDecode(raw) as List;
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (e) {
      debugPrint('Error loading user addresses locally: $e');
      return [];
    }
  }

  /// Save a real registered worker profile locally
  Future<void> saveRegisteredWorkerLocally(Map<String, dynamic> workerData) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      const key = 'localpro_registered_workers_list';
      final raw = prefs.getString(key);
      List<dynamic> list = raw != null ? jsonDecode(raw) : [];
      final id = workerData['id'] ?? workerData['uid'] ?? 'w_${DateTime.now().millisecondsSinceEpoch}';

      list.removeWhere((item) => item['id'] == id || item['uid'] == id);
      list.insert(0, workerData);

      await prefs.setString(key, jsonEncode(list));
      debugPrint('SessionPersistenceService: Saved registered worker profile locally: $id (${workerData['name']})');
    } catch (e) {
      debugPrint('Error saving registered worker locally: $e');
    }
  }

  /// Get locally saved registered worker profiles
  Future<List<Map<String, dynamic>>> getRegisteredWorkersLocally() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      const key = 'localpro_registered_workers_list';
      final raw = prefs.getString(key);
      if (raw == null) return [];
      final list = jsonDecode(raw) as List;
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (e) {
      debugPrint('Error loading registered workers locally: $e');
      return [];
    }
  }

  /// Delete a saved address locally in SharedPreferences
  Future<void> deleteUserAddressLocally({
    required String uid,
    required String addressId,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = 'saved_addresses_$uid';
      final raw = prefs.getString(key);
      if (raw == null) return;
      List<dynamic> list = jsonDecode(raw);
      list.removeWhere((item) => item['id'] == addressId);
      await prefs.setString(key, jsonEncode(list));
    } catch (e) {
      debugPrint('Error deleting local address: $e');
    }
  }

  /// Save worker registration status by UID
  Future<void> saveWorkerRegistrationState(String uid, bool isRegistered) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('is_worker_registered_$uid', isRegistered);
    } catch (e) {
      debugPrint('Error saving worker registration state: $e');
    }
  }

  /// Get worker registration status by UID
  Future<bool> getWorkerRegistrationState(String uid) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final isReg = prefs.getBool('is_worker_registered_$uid');
      if (isReg == true) return true;

      // Fallback check: get local user profile fields for uid (email/phone)
      final userFields = await getUserProfileFields(uid);
      final uEmail = (userFields['email'] ?? '').trim().toLowerCase();
      final uPhone = (userFields['phone'] ?? '').replaceAll(RegExp(r'\D'), '');

      // Fallback check if user has a registered worker profile saved locally
      final workers = await getRegisteredWorkersLocally();
      return workers.any((w) {
        if (w['id'] == uid || w['uid'] == uid) {
          return w['isWorkerRegistered'] == true || w['onboardingCompleted'] == true || w['profileCompleted'] == true;
        }
        final isWorkerReg = w['isWorkerRegistered'] == true || w['onboardingCompleted'] == true || w['profileCompleted'] == true;
        if (!isWorkerReg) return false;

        final wEmail = (w['email']?.toString() ?? '').trim().toLowerCase();
        final wPhone = (w['phone']?.toString() ?? '').replaceAll(RegExp(r'\D'), '');
        if (uEmail.isNotEmpty && wEmail == uEmail) return true;
        if (uPhone.isNotEmpty && wPhone.isNotEmpty && (wPhone == uPhone || uPhone.endsWith(wPhone) || wPhone.endsWith(uPhone))) {
          return true;
        }
        return false;
      });
    } catch (e) {
      debugPrint('Error loading worker registration state: $e');
      return false;
    }
  }

  /// Save local onboarding progress step and draft field values for a professional
  Future<void> saveOnboardingProgressLocally(String uid, int step, Map<String, dynamic> draftData) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('worker_onboarding_step_$uid', step);
      await prefs.setString('worker_onboarding_draft_$uid', jsonEncode(draftData));
    } catch (e) {
      debugPrint('Error saving onboarding progress locally: $e');
    }
  }

  /// Load local onboarding progress step and draft fields for a professional
  Future<Map<String, dynamic>> getOnboardingProgressLocally(String uid) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final step = prefs.getInt('worker_onboarding_step_$uid') ?? 0;
      final rawDraft = prefs.getString('worker_onboarding_draft_$uid');
      final Map<String, dynamic> draft = rawDraft != null ? Map<String, dynamic>.from(jsonDecode(rawDraft)) : {};
      return {
        'step': step,
        'draft': draft,
      };
    } catch (e) {
      debugPrint('Error loading onboarding progress locally: $e');
      return {'step': 0, 'draft': <String, dynamic>{}};
    }
  }

  /// Save verification status locally
  Future<void> saveVerificationStatusLocally(String uid, String status, {String? rejectionReason}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('worker_verification_status_$uid', status);
      if (rejectionReason != null) {
        await prefs.setString('worker_rejection_reason_$uid', rejectionReason);
      }
    } catch (e) {
      debugPrint('Error saving verification status locally: $e');
    }
  }

  /// Get verification status locally
  Future<Map<String, String>> getVerificationStatusLocally(String uid) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final status = prefs.getString('worker_verification_status_$uid') ?? 'not_started';
      final reason = prefs.getString('worker_rejection_reason_$uid') ?? '';
      return {'status': status, 'reason': reason};
    } catch (e) {
      return {'status': 'not_started', 'reason': ''};
    }
  }
}
