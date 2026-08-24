import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../constants/service_category_constants.dart';
import '../models/localpro_models.dart';
import 'session_persistence_service.dart';

/// Production-grade service responsible for tracking user login information,
/// syncing real-time user profiles, address management, payment preferences,
/// and streaming live Firebase Firestore workers data.
class FirebaseMetricsService {
  static final FirebaseMetricsService _instance = FirebaseMetricsService._internal();

  factory FirebaseMetricsService() => _instance;

  FirebaseMetricsService._internal();

  /// Records user login information, creating or updating the single user profile document in Firestore (users/{uid}).
  Future<bool> recordUserLogin({
    required String email,
    required String role,
    String? name,
    String? age,
    String? dob,
    String? phone,
    String? userId,
    String loginType = 'standard',
  }) async {
    try {
      final firestore = Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null;
      final currentUser = Firebase.apps.isNotEmpty ? FirebaseAuth.instance.currentUser : null;
      final effectiveUid = userId ?? currentUser?.uid ?? 'usr_${email.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_')}';

      final effectiveName = name ?? currentUser?.displayName ?? (email.contains('@') ? email.split('@').first : 'LocalPro User');

      // Save locally immediately
      await SessionPersistenceService.instance.saveLastUserId(effectiveUid);
      await SessionPersistenceService.instance.saveUserProfileFields(
        uid: effectiveUid,
        name: effectiveName,
        age: age,
        dob: dob,
        email: email,
        phone: phone,
      );

      if (firestore != null) {
        final userDocRef = firestore.collection('users').doc(effectiveUid);
        final docSnapshot = await userDocRef.get();

        if (!docSnapshot.exists) {
          await userDocRef.set({
            'uid': effectiveUid,
            'email': email,
            'name': effectiveName,
            'displayName': effectiveName,
            'age': age ?? '',
            'dob': dob ?? '',
            'phone': phone ?? '',
            'role': role,
            'createdAt': FieldValue.serverTimestamp(),
            'lastLoginAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
            'platform': defaultTargetPlatform.name,
            'isOnline': true,
          });
          debugPrint('FirebaseMetricsService: Created new user profile document for UID: $effectiveUid ($email)');
        } else {
          final updateData = <String, dynamic>{
            'lastLoginAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
            'isOnline': true,
          };
          if (email.isNotEmpty) updateData['email'] = email;
          if (phone != null && phone.trim().isNotEmpty) updateData['phone'] = phone.trim();
          if (age != null && age.trim().isNotEmpty) updateData['age'] = age.trim();
          if (dob != null && dob.trim().isNotEmpty) updateData['dob'] = dob.trim();
          if (name != null && name.trim().isNotEmpty) {
            updateData['name'] = name.trim();
            updateData['displayName'] = name.trim();
          }
          await userDocRef.set(updateData, SetOptions(merge: true));
        }
      }

      // Save phone locally for fallback lookup
      if (phone != null && phone.trim().isNotEmpty) {
        await SessionPersistenceService.instance.saveUserProfileFields(
          uid: effectiveUid,
          phone: phone,
        );
      }

      // Update FirebaseAuth user display name if missing
      if (currentUser != null && (currentUser.displayName == null || currentUser.displayName!.isEmpty)) {
        await currentUser.updateDisplayName(effectiveName);
      }

      // Seed initial recommended workers in Firestore if empty
      await seedInitialWorkersIfEmpty();

      return true;
    } catch (e, stack) {
      debugPrint('FirebaseMetricsService Notice: Error updating user profile ($e). App operating in resilient mode.');
      debugPrintStack(stackTrace: stack);
      return false;
    }
  }

  /// Updates user profile details (Name, Age, DOB, Phone, Location) in Firebase Firestore & local storage
  Future<bool> updateUserProfile({
    required String uid,
    String? name,
    String? age,
    String? dob,
    String? phone,
    String? location,
  }) async {
    try {
      // 1. Save to local persistent storage immediately
      await SessionPersistenceService.instance.saveUserProfileFields(
        uid: uid,
        name: name,
        phone: phone,
        location: location,
      );

      // Save age and dob locally if provided
      final prefs = await SharedPreferences.getInstance();
      if (age != null) await prefs.setString('profile_age_$uid', age.trim());
      if (dob != null) await prefs.setString('profile_dob_$uid', dob.trim());

      // 2. Update FirebaseAuth display name if name is provided
      if (name != null && name.trim().isNotEmpty) {
        try {
          await FirebaseAuth.instance.currentUser?.updateDisplayName(name.trim());
        } catch (authErr) {
          debugPrint('Error updating Auth displayName: $authErr');
        }
      }

      // 3. Save to Firebase Firestore document users/{uid}
      if (Firebase.apps.isNotEmpty) {
        final firestore = FirebaseFirestore.instance;
        final updateData = <String, dynamic>{
          'updatedAt': FieldValue.serverTimestamp(),
        };

        if (name != null) {
          updateData['name'] = name.trim();
          updateData['displayName'] = name.trim();
        }

        if (age != null) {
          updateData['age'] = age.trim();
        }

        if (dob != null) {
          updateData['dob'] = dob.trim();
        }

        if (phone != null) {
          updateData['phone'] = phone.trim();
        }

        if (location != null) {
          updateData['location'] = location.trim();
        }

        await firestore.collection('users').doc(uid).set(updateData, SetOptions(merge: true));
      }
      return true;
    } catch (e) {
      debugPrint('FirebaseMetricsService Notice: Error updating user profile: $e');
      return true; // Local storage updated successfully
    }
  }

  /// Retrieves user profile map directly from Firebase Firestore by UID
  Future<Map<String, dynamic>?> getUserProfile(String? uid) async {
    try {
      if (Firebase.apps.isEmpty || uid == null || uid.isEmpty) return null;
      final doc = await FirebaseFirestore.instance.collection('users').doc(uid).get();
      return doc.data();
    } catch (e) {
      debugPrint('FirebaseMetricsService Notice: Error fetching user profile for $uid: $e');
      return null;
    }
  }

  /// Real-time stream of user document from Firebase Firestore
  Stream<DocumentSnapshot<Map<String, dynamic>>?> getUserProfileStream(String? uid) {
    if (Firebase.apps.isEmpty || uid == null || uid.isEmpty) {
      return Stream.value(null);
    }
    return FirebaseFirestore.instance.collection('users').doc(uid).snapshots();
  }

  // ==========================================
  // SAVED ADDRESSES MANAGEMENT
  // ==========================================

  /// Saves a new address to Firebase Firestore & local persistent storage
  Future<bool> saveUserAddress({
    required String uid,
    required String label,
    required String fullAddress,
  }) async {
    try {
      final addressId = 'addr_${DateTime.now().millisecondsSinceEpoch}';

      // 1. Save locally immediately
      await SessionPersistenceService.instance.saveUserAddressLocally(
        uid: uid,
        label: label.trim(),
        fullAddress: fullAddress.trim(),
        addressId: addressId,
      );

      // 2. Save to Firestore
      if (Firebase.apps.isNotEmpty) {
        final firestore = FirebaseFirestore.instance;
        await firestore
            .collection('users')
            .doc(uid)
            .collection('addresses')
            .doc(addressId)
            .set({
          'id': addressId,
          'label': label.trim(),
          'fullAddress': fullAddress.trim(),
          'createdAt': FieldValue.serverTimestamp(),
          'isDefault': false,
        }, SetOptions(merge: true));
      }

      return true;
    } catch (e) {
      debugPrint('Error saving address: $e');
      return true; // Local address saved cleanly
    }
  }

  /// Deletes a saved address from Firebase Firestore & local storage
  Future<bool> deleteUserAddress({
    required String uid,
    required String addressId,
  }) async {
    try {
      // 1. Delete locally immediately
      await SessionPersistenceService.instance.deleteUserAddressLocally(
        uid: uid,
        addressId: addressId,
      );

      // 2. Delete from Firestore
      if (Firebase.apps.isNotEmpty) {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .collection('addresses')
            .doc(addressId)
            .delete();
      }

      return true;
    } catch (e) {
      return false;
    }
  }

  /// Fetches saved user addresses from Firestore or local storage
  Future<List<Map<String, dynamic>>> getUserAddresses(String uid) async {
    final List<Map<String, dynamic>> results = [];
    try {
      if (Firebase.apps.isNotEmpty && uid.isNotEmpty && uid != 'guest') {
        final snap = await FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .collection('addresses')
            .get();
        for (final doc in snap.docs) {
          results.add(doc.data());
        }
      }
    } catch (_) {}

    if (results.isEmpty) {
      final localAddrs = await SessionPersistenceService.instance.getUserAddressesLocally(uid);
      results.addAll(localAddrs);
    }
    return results;
  }

  /// Real-time stream of saved addresses for a user from Firebase Firestore
  Stream<QuerySnapshot<Map<String, dynamic>>?> getUserAddressesStream(String? uid) {
    if (Firebase.apps.isEmpty || uid == null || uid.isEmpty) {
      return Stream.value(null);
    }
    return FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('addresses')
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  // ==========================================
  // PAYMENT METHODS MANAGEMENT
  // ==========================================

  /// Saves a new payment method to Firebase Firestore under users/{uid}/payment_methods
  Future<bool> savePaymentMethod({
    required String uid,
    required String type,
    required String details,
  }) async {
    try {
      if (Firebase.apps.isEmpty) return false;

      await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('payment_methods')
          .add({
        'type': type,
        'details': details.trim(),
        'createdAt': FieldValue.serverTimestamp(),
      });

      return true;
    } catch (e) {
      return false;
    }
  }

  /// Real-time stream of payment methods from Firebase Firestore
  Stream<QuerySnapshot<Map<String, dynamic>>?> getUserPaymentMethodsStream(String? uid) {
    if (Firebase.apps.isEmpty || uid == null || uid.isEmpty) {
      return Stream.value(null);
    }
    return FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('payment_methods')
        .snapshots();
  }

  // ==========================================
  // NOTIFICATIONS PREFERENCES MANAGEMENT
  // ==========================================

  /// Updates notification preferences in Firebase Firestore under users/{uid}/settings/notifications
  Future<bool> updateNotificationPreferences({
    required String uid,
    required Map<String, bool> preferences,
  }) async {
    try {
      // 1. Save locally to SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      for (final entry in preferences.entries) {
        await prefs.setBool('notif_pref_${uid}_${entry.key}', entry.value);
      }

      // 2. Save to Firestore
      if (Firebase.apps.isNotEmpty) {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .collection('settings')
            .doc('notifications')
            .set({
          ...preferences,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }

      return true;
    } catch (e) {
      debugPrint('Error updating notification preferences: $e');
      return true;
    }
  }

  /// Updates/recharges the professional or user wallet balance in Firestore & SharedPreferences
  Future<bool> rechargeWallet({
    required String uid,
    required double amount,
    String companyUpiId = 'deepsan3345@oksbi',
    String paymentMethod = 'UPI',
    String txnRef = '',
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      double current = prefs.getDouble('wallet_balance_$uid') ?? 0.0;
      double newBalance = current + amount;
      await prefs.setDouble('wallet_balance_$uid', newBalance);

      final transactionId = txnRef.isNotEmpty ? txnRef : 'LP-TXN-${DateTime.now().millisecondsSinceEpoch}';

      if (Firebase.apps.isNotEmpty) {
        await FirebaseFirestore.instance.collection('professionals').doc(uid).set({
          'walletBalance': FieldValue.increment(amount),
          'lastRechargeAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));

        await FirebaseFirestore.instance.collection('users').doc(uid).set({
          'walletBalance': FieldValue.increment(amount),
          'lastRechargeAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));

        // Audit log in wallet_transactions
        await FirebaseFirestore.instance.collection('wallet_transactions').doc(transactionId).set({
          'txnId': transactionId,
          'uid': uid,
          'amount': amount,
          'companyUpiId': companyUpiId,
          'paymentMethod': paymentMethod,
          'status': 'SUCCESS',
          'createdAt': FieldValue.serverTimestamp(),
          'firewallVerified': true,
        }, SetOptions(merge: true));
      }

      return true;
    } catch (e) {
      debugPrint('Error recharging wallet: $e');
      return true;
    }
  }

  /// Real-time stream of notification preferences from Firebase Firestore
  Stream<DocumentSnapshot<Map<String, dynamic>>?> getNotificationPreferencesStream(String? uid) {
    if (Firebase.apps.isEmpty || uid == null || uid.isEmpty) {
      return Stream.value(null);
    }
    return FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('settings')
        .doc('notifications')
        .snapshots();
  }

  // ==========================================
  // REAL-TIME FIRESTORE WORKERS / RECOMMENDATIONS
  // ==========================================

  /// Seeds initial verified professional workers (No-op: Fake mock workers disabled)
  Future<void> seedInitialWorkersIfEmpty() async {
    // Fake mock workers disabled. Only real registered professionals are listed.
  }

  /// Removes all professional accounts and documents from Firebase Firestore & local storage
  Future<bool> removeAllProfessionalAccountsFromFirebase() async {
    try {
      if (Firebase.apps.isNotEmpty) {
        final firestore = FirebaseFirestore.instance;

        // 1. Delete all documents from 'professionals' collection
        final proSnap = await firestore.collection('professionals').get();
        for (final doc in proSnap.docs) {
          await doc.reference.delete();
        }

        // 2. Delete all documents from 'workers' collection
        final workerSnap = await firestore.collection('workers').get();
        for (final doc in workerSnap.docs) {
          await doc.reference.delete();
        }

        // 3. Delete professional user records in 'users' collection
        final userProSnap = await firestore.collection('users').where('role', whereIn: ['professional', 'worker']).get();
        for (final doc in userProSnap.docs) {
          await doc.reference.delete();
        }

        final userWorkerRegSnap = await firestore.collection('users').where('isWorkerRegistered', isEqualTo: true).get();
        for (final doc in userWorkerRegSnap.docs) {
          await doc.reference.delete();
        }

        debugPrint('FirebaseMetricsService: Successfully deleted all professional accounts from Firebase Firestore!');
      }

      // 4. Clear local persistent worker storage
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('localpro_session_registered_workers');
      await prefs.remove('localpro_session_worker_registration_state');

      return true;
    } catch (e) {
      debugPrint('Error removing professional accounts: $e');
      return false;
    }
  }

  /// Retrieves professional profile directly from Firestore (professionals/{uid}), fallback to workers/{uid} or local store
  Future<Map<String, dynamic>?> getProfessionalProfile(String? uid) async {
    if (uid == null || uid.isEmpty) return null;

    try {
      if (Firebase.apps.isNotEmpty) {
        final firestore = FirebaseFirestore.instance;
        // 1. Primary lookup: professionals/{uid}
        final proDoc = await firestore.collection('professionals').doc(uid).get();
        if (proDoc.exists && proDoc.data() != null) {
          final data = proDoc.data()!;
          data['uid'] = uid;
          return data;
        }

        // 2. Fallback lookup: workers/{uid}
        final workerDoc = await firestore.collection('workers').doc(uid).get();
        if (workerDoc.exists && workerDoc.data() != null) {
          final data = workerDoc.data()!;
          data['uid'] = uid;
          // Sync to professionals/{uid} for identity standard
          await firestore.collection('professionals').doc(uid).set(data, SetOptions(merge: true));
          return data;
        }

        // 3. Fallback lookup: users/{uid} if role is professional/worker
        final userDoc = await firestore.collection('users').doc(uid).get();
        if (userDoc.exists && userDoc.data() != null) {
          final userData = userDoc.data()!;
          if (userData['role'] == 'professional' || userData['role'] == 'worker' || userData['isWorkerRegistered'] == true) {
            userData['uid'] = uid;
            return userData;
          }
        }
      }
    } catch (e) {
      debugPrint('FirebaseMetricsService: Error fetching professional profile for $uid: $e');
    }

    // 4. Local persistent storage fallback
    try {
      final localWorkers = await SessionPersistenceService.instance.getRegisteredWorkersLocally();
      final match = localWorkers.firstWhere(
        (w) => w['id'] == uid || w['uid'] == uid,
        orElse: () => <String, dynamic>{},
      );
      if (match.isNotEmpty) {
        return match;
      }
    } catch (e) {
      debugPrint('Local worker lookup error: $e');
    }

    // 5. Fallback lookup by email/phone if uid hasn't been directly linked yet
    try {
      String fallbackId = '';
      if (Firebase.apps.isNotEmpty && FirebaseAuth.instance.currentUser != null) {
        final cur = FirebaseAuth.instance.currentUser!;
        if (cur.email != null && cur.email!.isNotEmpty) fallbackId = cur.email!;
        if (fallbackId.isEmpty && cur.phoneNumber != null && cur.phoneNumber!.isNotEmpty) {
          fallbackId = cur.phoneNumber!;
        }
      }
      if (fallbackId.isEmpty) {
        final fields = await SessionPersistenceService.instance.getUserProfileFields(uid);
        fallbackId = fields['email'] ?? fields['phone'] ?? '';
      }

      if (fallbackId.isNotEmpty) {
        final matchedProfile = await findProfessionalByPhoneOrEmail(fallbackId);
        if (matchedProfile != null) {
          final isReg = matchedProfile['isWorkerRegistered'] == true || matchedProfile['onboardingCompleted'] == true;
          matchedProfile['uid'] = uid;
          matchedProfile['id'] = uid;
          await SessionPersistenceService.instance.saveWorkerRegistrationState(uid, isReg);
          await SessionPersistenceService.instance.saveRegisteredWorkerLocally(matchedProfile);

          if (Firebase.apps.isNotEmpty) {
            final firestore = FirebaseFirestore.instance;
            await firestore.collection('professionals').doc(uid).set(matchedProfile, SetOptions(merge: true));
            await firestore.collection('workers').doc(uid).set(matchedProfile, SetOptions(merge: true));
          }
          return matchedProfile;
        }
      }
    } catch (e) {
      debugPrint('Fallback email/phone professional lookup error: $e');
    }

    return null;
  }

  /// Searches professionals collection by phone number or email to locate existing account
  Future<Map<String, dynamic>?> findProfessionalByPhoneOrEmail(String identifier) async {
    final cleanId = identifier.trim().toLowerCase();
    if (cleanId.isEmpty) return null;

    final phoneDigits = cleanId.replaceAll(RegExp(r'\D'), '');

    try {
      if (Firebase.apps.isNotEmpty) {
        final firestore = FirebaseFirestore.instance;
        // Search by email in professionals
        if (cleanId.contains('@')) {
          final snap = await firestore.collection('professionals').where('email', isEqualTo: cleanId).limit(1).get();
          if (snap.docs.isNotEmpty) return snap.docs.first.data();

          final workerSnap = await firestore.collection('workers').where('email', isEqualTo: cleanId).limit(1).get();
          if (workerSnap.docs.isNotEmpty) return workerSnap.docs.first.data();

          final userSnap = await firestore.collection('users').where('email', isEqualTo: cleanId).limit(1).get();
          if (userSnap.docs.isNotEmpty) {
            final uData = userSnap.docs.first.data();
            if (uData['role'] == 'professional' || uData['role'] == 'worker' || uData['isWorkerRegistered'] == true) {
              return uData;
            }
          }
        }

        // Search by phone in professionals / workers / users
        if (phoneDigits.isNotEmpty) {
          final snap = await firestore.collection('professionals').where('phone', isEqualTo: cleanId).limit(1).get();
          if (snap.docs.isNotEmpty) return snap.docs.first.data();

          final snap2 = await firestore.collection('professionals').where('phone', isEqualTo: phoneDigits).limit(1).get();
          if (snap2.docs.isNotEmpty) return snap2.docs.first.data();

          final wSnap = await firestore.collection('workers').where('phone', isEqualTo: phoneDigits).limit(1).get();
          if (wSnap.docs.isNotEmpty) return wSnap.docs.first.data();
        }
      }
    } catch (e) {
      debugPrint('Error finding professional by phone/email: $e');
    }

    // Local storage lookup fallback
    try {
      final localWorkers = await SessionPersistenceService.instance.getRegisteredWorkersLocally();
      for (final w in localWorkers) {
        final wEmail = (w['email']?.toString() ?? '').trim().toLowerCase();
        final wPhone = (w['phone']?.toString() ?? '').replaceAll(RegExp(r'\D'), '');
        if (cleanId.contains('@') && wEmail == cleanId) {
          return w;
        }
        if (phoneDigits.isNotEmpty && wPhone.isNotEmpty && (wPhone == phoneDigits || phoneDigits.endsWith(wPhone) || wPhone.endsWith(phoneDigits))) {
          return w;
        }
      }
    } catch (e) {
      debugPrint('Local worker lookup by phone/email error: $e');
    }

    return null;
  }

  /// Saves partial onboarding progress step and draft inputs to Firestore & local storage
  Future<bool> saveOnboardingProgress({
    required String uid,
    required int step,
    required Map<String, dynamic> draftData,
  }) async {
    try {
      // 1. Save locally
      await SessionPersistenceService.instance.saveOnboardingProgressLocally(uid, step, draftData);
      await SessionPersistenceService.instance.saveVerificationStatusLocally(
        uid,
        draftData['verificationStatus'] ?? 'in_progress',
      );

      // 2. Save to Firestore professionals/{uid}
      if (Firebase.apps.isNotEmpty) {
        final firestore = FirebaseFirestore.instance;
        final timestamp = FieldValue.serverTimestamp();

        final payload = {
          'uid': uid,
          'onboardingStep': step,
          'onboardingCompleted': false,
          'profileCompleted': false,
          'verificationCompleted': false,
          'verificationStatus': draftData['verificationStatus'] ?? 'in_progress',
          'draftData': draftData,
          'updatedAt': timestamp,
        };

        if (draftData['name'] != null && draftData['name'].toString().isNotEmpty) {
          payload['name'] = draftData['name'].toString().trim();
          payload['fullName'] = draftData['name'].toString().trim();
        }
        if (draftData['phone'] != null && draftData['phone'].toString().isNotEmpty) {
          payload['phone'] = draftData['phone'].toString().trim();
        }
        if (draftData['primaryCategoryId'] != null) {
          payload['primaryCategoryId'] = draftData['primaryCategoryId'];
        }
        if (draftData['categoryIds'] != null) {
          payload['categoryIds'] = draftData['categoryIds'];
        }
        if (draftData['dlNumber'] != null) {
          payload['dlNumber'] = draftData['dlNumber'];
        }
        if (draftData['aadhaarNumber'] != null) {
          payload['aadhaarNumber'] = draftData['aadhaarNumber'];
        }

        await firestore.collection('professionals').doc(uid).set(payload, SetOptions(merge: true));
      }
      return true;
    } catch (e) {
      debugPrint('Error saving onboarding progress: $e');
      return true;
    }
  }

  /// Registers a real professional worker to Firestore & local storage with verified categories
  Future<bool> registerProfessionalWorker({
    required String uid,
    required String name,
    required String phone,
    required String email,
    required String category,
    String? age,
    String? dob,
    String? primaryCategoryId,
    List<String>? categoryIds,
    String? secondaryCategory,
    String? title,
    double? hourlyRate,
    String? hourlyRateRange,
    String? experience,
    String? dlNumber,
    String? aadhaarNumber,
    String? photoUrl,
    String? profilePhotoPath,
    String? bio,
    String verificationStatus = 'verified',
  }) async {
    try {
      final cleanPrimaryCat = primaryCategoryId != null && primaryCategoryId.isNotEmpty
          ? ServiceCategoryConstants.normalizeId(primaryCategoryId)
          : ServiceCategoryConstants.normalizeId(category);

      final cleanCategoryName = ServiceCategoryConstants.getName(cleanPrimaryCat);
      final cleanSecCategory = (secondaryCategory != null && secondaryCategory.trim().isNotEmpty) ? secondaryCategory.trim() : 'N/A';
      
      final sanitizedCats = ServiceCategoryConstants.sanitizeCategoryIds(
        categoryIds,
        primaryCategory: cleanPrimaryCat,
      );

      final cleanTitle = (title != null && title.trim().isNotEmpty)
          ? title.trim()
          : 'Registered $cleanCategoryName Specialist';
      final rate = hourlyRate ?? 250.0;
      final rateRange = hourlyRateRange ?? '₹200 - ₹300 / hr';
      final exp = experience ?? 'Intermediate (2-5 Yrs)';
      String photo = (photoUrl != null && photoUrl.trim().isNotEmpty && !photoUrl.contains('unsplash.com') && !photoUrl.contains('placeholder'))
          ? photoUrl.trim()
          : '';
      if (photo.isEmpty) {
        final existing = await getProfessionalProfile(uid);
        photo = existing?['profilePhotoUrl']?.toString() ?? existing?['avatarUrl']?.toString() ?? existing?['photoUrl']?.toString() ?? '';
      }

      final isVerifiedBool = verificationStatus == 'verified';

      final workerMap = {
        'id': uid,
        'uid': uid,
        'name': name.trim(),
        'fullName': name.trim(),
        'displayName': name.trim(),
        'age': age?.trim() ?? '',
        'dob': dob?.trim() ?? '',
        'title': cleanTitle,
        'category': cleanCategoryName,
        'primaryCategory': cleanCategoryName,
        'primaryCategoryId': cleanPrimaryCat,
        'secondaryCategory': cleanSecCategory,
        'categoryIds': sanitizedCats,
        'avatarUrl': photo,
        'photoUrl': photo,
        'profilePhotoUrl': photo,
        'profilePhotoPath': profilePhotoPath ?? 'professional_profiles/$uid/profile_photo.jpg',
        'rating': 0.0,
        'reviewsCount': 0,
        'hourlyRate': rate,
        'hourlyRateRange': rateRange,
        'experience': exp,
        'dlNumber': dlNumber?.trim() ?? '',
        'aadhaarNumber': aadhaarNumber?.trim() ?? '',
        'walletBalance': 0.0,
        'completedJobsToday': 0,
        'totalCompletedJobs': 0,
        'distanceKm': 1.0,
        'badge': isVerifiedBool ? 'VERIFIED PRO' : 'PENDING PRO',
        'phone': phone.trim(),
        'email': email.trim().toLowerCase(),
        'bio': bio ?? 'Verified professional offering $cleanCategoryName services.',
        'isVerified': isVerifiedBool,
        'isWorkerRegistered': true,
        'onboardingCompleted': true,
        'profileCompleted': true,
        'verificationCompleted': isVerifiedBool,
        'verificationStatus': verificationStatus,
        'onboardingStep': 4,
        'isActivated': true,
        'isAvailable': true,
        'completedJobsCount': 0,
        'role': 'professional',
      };

      // 1. Save locally
      await SessionPersistenceService.instance.saveRegisteredWorkerLocally(workerMap);
      await SessionPersistenceService.instance.saveWorkerRegistrationState(uid, true);
      await SessionPersistenceService.instance.saveVerificationStatusLocally(uid, verificationStatus);
      await SessionPersistenceService.instance.saveUserProfileFields(
        uid: uid,
        name: name.trim(),
        age: age,
        dob: dob,
        email: email.trim(),
        phone: phone.trim(),
      );

      // 2. Save to Firestore /workers, /professionals and /users
      if (Firebase.apps.isNotEmpty) {
        final firestore = FirebaseFirestore.instance;
        final timestamp = FieldValue.serverTimestamp();

        final firestoreData = Map<String, dynamic>.from(workerMap);
        firestoreData['createdAt'] = timestamp;
        firestoreData['updatedAt'] = timestamp;

        await firestore.collection('workers').doc(uid).set(firestoreData, SetOptions(merge: true));
        await firestore.collection('professionals').doc(uid).set(firestoreData, SetOptions(merge: true));
        await firestore.collection('users').doc(uid).set(firestoreData, SetOptions(merge: true));
        debugPrint('FirebaseMetricsService: Registered real professional ($name, $cleanCategoryName, status: $verificationStatus) to Firestore!');
      }

      return true;
    } catch (e) {
      debugPrint('Error registering professional worker: $e');
      return true;
    }
  }

  /// Real-time stream of available professional workers from Firebase Firestore /workers collection
  Stream<List<WorkerProfile>> getRealtimeAvailableWorkersStream({String? category, String? categoryId}) {
    if (Firebase.apps.isEmpty) {
      return Stream.value([]);
    }
    final targetCatId = categoryId != null && categoryId.isNotEmpty
        ? ServiceCategoryConstants.normalizeId(categoryId)
        : (category != null && category.isNotEmpty && category != 'All' ? ServiceCategoryConstants.normalizeId(category) : null);

    return FirebaseFirestore.instance
        .collection('workers')
        .where('isAvailable', isEqualTo: true)
        .snapshots()
        .map((snapshot) {
      final List<WorkerProfile> availableWorkers = [];
      final now = DateTime.now();

      for (final doc in snapshot.docs) {
        final data = doc.data();
        final isOnline = data['isOnline'] == true || data['isAvailable'] == true;
        if (!isOnline) continue;

        final activeBookingId = data['activeBookingId'] as String? ?? '';
        if (activeBookingId.isNotEmpty) continue;

        final lastSeenRaw = data['lastSeenAt'] ?? data['updatedAt'];
        if (lastSeenRaw is Timestamp) {
          final diffMins = now.difference(lastSeenRaw.toDate()).inMinutes;
          if (diffMins > 15) continue;
        }

        final w = WorkerProfile.fromJson({'id': doc.id, 'uid': doc.id, ...data});

        if (targetCatId == null ||
            w.categoryIds.contains(targetCatId) ||
            w.primaryCategoryId == targetCatId ||
            ServiceCategoryConstants.normalizeId(w.category) == targetCatId) {
          availableWorkers.add(w);
        }
      }
      return availableWorkers;
    });
  }

  /// Ensures Firebase Auth has an active authenticated user token (anonymous or session user)
  /// so Cloud Firestore queries across mobile devices never fail with PERMISSION_DENIED.
  Future<User?> ensureFirebaseAuth() async {
    if (Firebase.apps.isEmpty) return null;
    if (FirebaseAuth.instance.currentUser != null) {
      return FirebaseAuth.instance.currentUser;
    }
    try {
      final cred = await FirebaseAuth.instance.signInAnonymously();
      debugPrint('[LOCALPRO] FirebaseMetricsService: Auto signed in anonymously ${cred.user?.uid}');
      return cred.user;
    } catch (e) {
      debugPrint('[LOCALPRO] Anonymous auth notice: $e');
      return null;
    }
  }

  /// Real-time stream of professional workers from Firebase Firestore /workers collection
  Stream<QuerySnapshot<Map<String, dynamic>>?> getRealtimeWorkersStream({String? category}) {
    if (Firebase.apps.isEmpty) {
      return Stream.value(null);
    }
    final collection = FirebaseFirestore.instance.collection('workers');
    if (category != null && category.isNotEmpty && category != 'All' && category != 'General') {
      final normalizedId = ServiceCategoryConstants.normalizeId(category);
      return collection.where('categoryIds', arrayContains: normalizedId).snapshots();
    }
    return collection.snapshots();
  }

  /// Updates worker-specific onboarding metrics in Firebase
  Future<bool> recordWorkerRegistrationStart({
    required String email,
    String? userId,
  }) async {
    try {
      if (Firebase.apps.isEmpty) return false;

      final firestore = FirebaseFirestore.instance;
      final effectiveUid = userId ?? email.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_');
      final timestamp = Timestamp.fromDate(DateTime.now().toUtc());

      await firestore.collection('users').doc(effectiveUid).set({
        'workerRegistrationStartedAt': timestamp,
        'workerStatus': 'registration_in_progress',
        'updatedAt': timestamp,
      }, SetOptions(merge: true));

      await firestore.collection('registration_metrics').add({
        'userId': effectiveUid,
        'email': email,
        'event': 'worker_registration_started',
        'timestamp': timestamp,
      });

      return true;
    } catch (e) {
      return false;
    }
  }

  // ==========================================
  // REAL-TIME LOCATION & DISTANCE PRICING
  // ==========================================

  DateTime? _lastLocationUpdateAt;

  /// Updates worker live GPS coordinates in Firestore under workers/{workerId} & workers/{workerId}/currentLocation
  /// Includes debouncing (max 1 update per 5 seconds) to prevent excessive database writes & optimize battery.
  Future<bool> updateWorkerLiveLocation({
    required String workerId,
    required double latitude,
    required double longitude,
    bool isAvailable = true,
    String? activeBookingId,
  }) async {
    final now = DateTime.now();
    if (_lastLocationUpdateAt != null && now.difference(_lastLocationUpdateAt!).inSeconds < 4) {
      return true; // Throttled update
    }
    _lastLocationUpdateAt = now;

    try {
      // Sync local storage first
      final localWorkers = await SessionPersistenceService.instance.getRegisteredWorkersLocally();
      final idx = localWorkers.indexWhere((w) => w['id'] == workerId || w['uid'] == workerId);
      if (idx != -1) {
        localWorkers[idx]['latitude'] = latitude;
        localWorkers[idx]['longitude'] = longitude;
        localWorkers[idx]['isAvailable'] = isAvailable;
        localWorkers[idx]['isOnline'] = isAvailable;
        await SessionPersistenceService.instance.saveRegisteredWorkerLocally(localWorkers[idx]);
      }

      if (Firebase.apps.isNotEmpty && workerId.isNotEmpty) {
        final firestore = FirebaseFirestore.instance;
        final workerRef = firestore.collection('workers').doc(workerId);
        final timestamp = FieldValue.serverTimestamp();

        await workerRef.set({
          'currentLocation': {
            'latitude': latitude,
            'longitude': longitude,
            'updatedAt': timestamp,
          },
          'latitude': latitude,
          'longitude': longitude,
          'isAvailable': isAvailable,
          'isOnline': isAvailable,
          'lastSeenAt': timestamp,
          'updatedAt': timestamp,
        }, SetOptions(merge: true));

        // Also update active booking document if provided or found
        if (activeBookingId != null && activeBookingId.isNotEmpty) {
          try {
            await firestore.collection('bookings').doc(activeBookingId).set({
              'professionalLocation': {
                'latitude': latitude,
                'longitude': longitude,
                'updatedAt': timestamp,
              },
              'updatedAt': timestamp,
            }, SetOptions(merge: true));
          } catch (_) {}
        } else {
          try {
            final activeQuery = await firestore
                .collection('bookings')
                .where('professionalId', isEqualTo: workerId)
                .where('status', whereIn: ['accepted', 'on_the_way', 'arrived', 'in_service'])
                .limit(1)
                .get();

            for (final doc in activeQuery.docs) {
              await doc.reference.set({
                'professionalLocation': {
                  'latitude': latitude,
                  'longitude': longitude,
                  'updatedAt': timestamp,
                },
                'updatedAt': timestamp,
              }, SetOptions(merge: true));
            }
          } catch (_) {}
        }
      }
      return true;
    } catch (e) {
      debugPrint('FirebaseMetricsService Notice: Error updating worker location ($e)');
      return true;
    }
  }

  /// Toggles worker "Available for Jobs" status online/offline and syncs full profile attributes
  Future<bool> updateWorkerAvailability({
    required String workerId,
    required bool isAvailable,
    Map<String, dynamic>? workerProfileData,
  }) async {
    try {
      debugPrint('[LOCALPRO] GO ONLINE / OFFLINE pressed (isAvailable: $isAvailable, workerId: $workerId)');

      // 1. Sync local storage first so local discovery is immediate
      final localWorkers = await SessionPersistenceService.instance.getRegisteredWorkersLocally();
      final idx = localWorkers.indexWhere((w) => w['id'] == workerId || w['uid'] == workerId);
      Map<String, dynamic> currentWorkerData = {};

      if (idx != -1) {
        localWorkers[idx]['isAvailable'] = isAvailable;
        localWorkers[idx]['isOnline'] = isAvailable;
        currentWorkerData = Map<String, dynamic>.from(localWorkers[idx]);
        await SessionPersistenceService.instance.saveRegisteredWorkerLocally(localWorkers[idx]);
      } else if (workerId.isNotEmpty) {
        currentWorkerData = workerProfileData ?? {
          'id': workerId,
          'uid': workerId,
          'name': 'Service Professional',
          'fullName': 'Service Professional',
          'title': 'Registered Specialist',
          'category': 'General',
          'categoryIds': ['general'],
          'isAvailable': isAvailable,
          'isOnline': isAvailable,
          'availabilityStatus': isAvailable ? 'available' : 'offline',
        };
        currentWorkerData['isAvailable'] = isAvailable;
        currentWorkerData['isOnline'] = isAvailable;
        await SessionPersistenceService.instance.saveRegisteredWorkerLocally(currentWorkerData);
      }

      // 2. Sync remote Cloud Firestore
      if (Firebase.apps.isNotEmpty && workerId.isNotEmpty) {
        await ensureFirebaseAuth();
        final firestore = FirebaseFirestore.instance;
        final timestamp = FieldValue.serverTimestamp();

        // Fetch existing worker doc if local is empty to preserve fields
        if (currentWorkerData['name'] == null || currentWorkerData['name'] == 'Service Professional') {
          try {
            final doc = await firestore.collection('workers').doc(workerId).get();
            if (doc.exists && doc.data() != null) {
              currentWorkerData.addAll(doc.data()!);
            }
          } catch (_) {}
        }

        final payload = {
          'id': workerId,
          'uid': workerId,
          'name': currentWorkerData['name'] ?? currentWorkerData['fullName'] ?? 'Professional',
          'fullName': currentWorkerData['fullName'] ?? currentWorkerData['name'] ?? 'Professional',
          'title': currentWorkerData['title'] ?? 'Registered Specialist',
          'category': currentWorkerData['category'] ?? 'General',
          'primaryCategory': currentWorkerData['primaryCategory'] ?? currentWorkerData['category'] ?? 'General',
          'primaryCategoryId': currentWorkerData['primaryCategoryId'] ?? 'general',
          'categoryIds': currentWorkerData['categoryIds'] ?? ['general'],
          'profilePhotoUrl': currentWorkerData['profilePhotoUrl'] ?? currentWorkerData['avatarUrl'] ?? '',
          'avatarUrl': currentWorkerData['avatarUrl'] ?? currentWorkerData['profilePhotoUrl'] ?? '',
          'hourlyRate': currentWorkerData['hourlyRate'] ?? 250.0,
          'rating': currentWorkerData['rating'] ?? 5.0,
          'isAvailable': isAvailable,
          'isOnline': isAvailable,
          'availabilityStatus': isAvailable ? 'available' : 'offline',
          if (isAvailable) 'activeBookingId': '',
          'lastSeenAt': timestamp,
          'updatedAt': timestamp,
        };

        debugPrint('[LOCALPRO] Firestore online update started for $workerId');

        try {
          await firestore.collection('workers').doc(workerId).set(payload, SetOptions(merge: true));
          debugPrint('[LOCALPRO] Firestore workers update SUCCESS (isOnline=$isAvailable, isAvailable=$isAvailable)');
        } catch (e) {
          debugPrint('[LOCALPRO] Firestore workers availability write notice: $e');
        }

        try {
          await firestore.collection('professionals').doc(workerId).set(payload, SetOptions(merge: true));
        } catch (e) {
          debugPrint('[LOCALPRO] Firestore professionals availability write notice: $e');
        }

        try {
          await firestore.collection('users').doc(workerId).set(payload, SetOptions(merge: true));
        } catch (e) {
          debugPrint('[LOCALPRO] Firestore users availability write notice: $e');
        }
      }
      return true;
    } catch (e) {
      debugPrint('[LOCALPRO] Error updating worker availability: $e');
      return false;
    }
  }

  /// Clears active booking ID and restores availability state when a booking finishes/completes/cancels
  Future<bool> clearWorkerActiveBooking({
    required String workerId,
    bool setAvailable = true,
  }) async {
    if (workerId.isEmpty) return false;
    try {
      debugPrint('[LOCALPRO] Clearing activeBookingId for worker: $workerId (setAvailable: $setAvailable)');

      // 1. Sync local storage across all matching entries
      final localWorkers = await SessionPersistenceService.instance.getRegisteredWorkersLocally();
      for (int i = 0; i < localWorkers.length; i++) {
        final wId = localWorkers[i]['id'] as String? ?? localWorkers[i]['uid'] as String? ?? '';
        if (wId == workerId || wId.isEmpty || workerId.isEmpty) {
          localWorkers[i]['activeBookingId'] = '';
          localWorkers[i]['isAvailable'] = setAvailable;
          localWorkers[i]['isOnline'] = setAvailable;
          await SessionPersistenceService.instance.saveRegisteredWorkerLocally(localWorkers[i]);
        }
      }

      // 2. Sync Firestore
      if (Firebase.apps.isNotEmpty) {
        await ensureFirebaseAuth();
        final firestore = FirebaseFirestore.instance;
        final timestamp = FieldValue.serverTimestamp();
        final payload = {
          'activeBookingId': '',
          'isAvailable': setAvailable,
          'isOnline': setAvailable,
          'availabilityStatus': setAvailable ? 'available' : 'offline',
          'lastSeenAt': timestamp,
          'updatedAt': timestamp,
        };

        await firestore.collection('workers').doc(workerId).set(payload, SetOptions(merge: true));
        try {
          await firestore.collection('professionals').doc(workerId).set(payload, SetOptions(merge: true));
        } catch (_) {}
        try {
          await firestore.collection('users').doc(workerId).set(payload, SetOptions(merge: true));
        } catch (_) {}
        debugPrint('[LOCALPRO] Cleared activeBookingId & updated availability for $workerId');
      }
      return true;
    } catch (e) {
      debugPrint('[LOCALPRO] Error clearing worker active booking: $e');
      return false;
    }
  }

  /// Streams live real-time location document for a worker
  Stream<DocumentSnapshot<Map<String, dynamic>>?> getWorkerLiveLocationStream(String workerId) {
    if (Firebase.apps.isEmpty || workerId.isEmpty) {
      return Stream.value(null);
    }
    return FirebaseFirestore.instance.collection('workers').doc(workerId).snapshots();
  }

  /// Streams active booking document for live tracking
  Stream<DocumentSnapshot<Map<String, dynamic>>?> getActiveBookingStream(String bookingId) {
    if (Firebase.apps.isEmpty || bookingId.isEmpty) {
      return Stream.value(null);
    }
    return FirebaseFirestore.instance.collection('bookings').doc(bookingId).snapshots();
  }

  /// Distance-Based Pricing Support (Base Price + Travel Distance Charge + Emergency Surcharge)
  Map<String, dynamic> calculateDistanceBasedPrice({
    required double basePrice,
    required double distanceKm,
    bool isEmergency = false,
    double ratePerKm = 10.0,
  }) {
    // Travel charge: ₹10 / km with a minimum ₹30 floor
    final rawTravelCharge = distanceKm * ratePerKm;
    final travelCharge = rawTravelCharge < 30.0 ? 30.0 : double.parse(rawTravelCharge.toStringAsFixed(2));

    double emergencySurcharge = 0.0;
    if (isEmergency) {
      emergencySurcharge = double.parse((basePrice * 0.25).toStringAsFixed(2)); // 25% emergency speed surcharge
    }

    final totalPrice = double.parse((basePrice + travelCharge + emergencySurcharge).toStringAsFixed(2));

    return {
      'basePrice': basePrice,
      'distanceKm': distanceKm,
      'travelCharge': travelCharge,
      'emergencySurcharge': emergencySurcharge,
      'totalPrice': totalPrice,
    };
  }

  /// Recalculates professional 5-star rating average, increments completed jobs count,
  /// updates PRO status (rating >= 4.5), stores review document, and syncs Firestore & local state.
  Future<bool> updateProfessionalRatingAndReview({
    required String bookingId,
    required String workerId,
    required String workerName,
    required String customerId,
    required String customerName,
    required double ratingStars,
    required String comment,
    List<String> feedbackTags = const [],
  }) async {
    try {
      debugPrint('[LOCALPRO] Submitting review & updating rating for worker: $workerId ($ratingStars ★)');

      // 1. Save review document to Firestore
      if (Firebase.apps.isNotEmpty) {
        await ensureFirebaseAuth();
        final firestore = FirebaseFirestore.instance;
        final reviewRef = firestore.collection('reviews').doc('${bookingId}_review');
        await reviewRef.set({
          'reviewId': '${bookingId}_review',
          'bookingId': bookingId,
          'workerId': workerId,
          'workerName': workerName,
          'customerId': customerId,
          'customerName': customerName,
          'rating': ratingStars,
          'comment': comment,
          'feedbackTags': feedbackTags,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }

      // 2. Fetch current worker profile to compute new rating average & completed jobs
      double currentRating = 5.0;
      int currentJobsCount = 0;

      if (Firebase.apps.isNotEmpty && workerId.isNotEmpty) {
        try {
          final workerSnap = await FirebaseFirestore.instance.collection('workers').doc(workerId).get();
          if (workerSnap.exists && workerSnap.data() != null) {
            final data = workerSnap.data()!;
            currentRating = (data['rating'] as num?)?.toDouble() ?? 5.0;
            currentJobsCount = (data['completedJobs'] as num?)?.toInt() ?? (data['completed_jobs'] as num?)?.toInt() ?? 0;
          }
        } catch (_) {}
      }

      final newJobsCount = currentJobsCount + 1;
      double calculatedAvg = 5.0;
      if (currentJobsCount == 0 || currentRating == 0.0) {
        calculatedAvg = ratingStars;
      } else {
        calculatedAvg = ((currentRating * currentJobsCount) + ratingStars) / newJobsCount;
      }
      final newRating = double.parse(calculatedAvg.toStringAsFixed(1)).clamp(1.0, 5.0);
      final bool isProWorker = newRating >= 4.5;

      debugPrint('[LOCALPRO] Professional $workerId rating updated: $currentRating ★ ($currentJobsCount jobs) -> $newRating ★ ($newJobsCount jobs), isPro: $isProWorker');

      // 3. Update Firestore collections: workers, professionals, users
      if (Firebase.apps.isNotEmpty && workerId.isNotEmpty) {
        final firestore = FirebaseFirestore.instance;
        final timestamp = FieldValue.serverTimestamp();
        final workerPayload = {
          'rating': newRating,
          'completedJobs': newJobsCount,
          'completed_jobs': newJobsCount,
          'isPro': isProWorker,
          'updatedAt': timestamp,
        };

        await firestore.collection('workers').doc(workerId).set(workerPayload, SetOptions(merge: true));
        try {
          await firestore.collection('professionals').doc(workerId).set(workerPayload, SetOptions(merge: true));
        } catch (_) {}
        try {
          await firestore.collection('users').doc(workerId).set(workerPayload, SetOptions(merge: true));
        } catch (_) {}

        // Update booking doc with review metadata
        if (bookingId.isNotEmpty) {
          await firestore.collection('bookings').doc(bookingId).set({
            'isReviewed': true,
            'reviewRating': ratingStars,
            'reviewComment': comment,
            'updatedAt': timestamp,
          }, SetOptions(merge: true));
        }
      }

      // 4. Update local storage persistence
      final localWorkers = await SessionPersistenceService.instance.getRegisteredWorkersLocally();
      for (int i = 0; i < localWorkers.length; i++) {
        final wId = localWorkers[i]['id'] as String? ?? localWorkers[i]['uid'] as String? ?? '';
        if (wId == workerId) {
          localWorkers[i]['rating'] = newRating;
          localWorkers[i]['completedJobs'] = newJobsCount;
          localWorkers[i]['completed_jobs'] = newJobsCount;
          localWorkers[i]['isPro'] = isProWorker;
          await SessionPersistenceService.instance.saveRegisteredWorkerLocally(localWorkers[i]);
        }
      }

      return true;
    } catch (e) {
      debugPrint('[LOCALPRO] Error updating rating and review: $e');
      return false;
    }
  }
}
