import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import '../models/localpro_models.dart';

extension BookingStatusNotificationX on BookingStatus {
  String get displayTitle {
    switch (this) {
      case BookingStatus.requested: return '🔔 New Job Request';
      case BookingStatus.accepted:  return '✅ Offer Accepted!';
      case BookingStatus.rejected:  return '❌ Request Rejected';
      case BookingStatus.onTheWay:  return '🚗 Professional on the way';
      case BookingStatus.arrived:   return '📍 Professional Arrived';
      case BookingStatus.inService: return '🔧 Service Started';
      case BookingStatus.finished:  return '✅ Service Finished';
      case BookingStatus.completed: return '⭐ Booking Completed';
      case BookingStatus.cancelled: return '❌ Booking Cancelled';
    }
  }

  String get displayMessage {
    switch (this) {
      case BookingStatus.requested:
        return 'Your booking request has been sent. Searching for professional response...';
      case BookingStatus.accepted:
        return 'Great news! Your professional accepted the booking request.';
      case BookingStatus.rejected:
        return 'The professional is currently unavailable for this request.';
      case BookingStatus.onTheWay:
        return 'Your professional is on the way. Live tracking enabled.';
      case BookingStatus.arrived:
        return 'Your professional has arrived at your service location.';
      case BookingStatus.inService:
        return 'Service has started. Billable timer is active.';
      case BookingStatus.finished:
        return 'Service completed by professional. Calculating final total...';
      case BookingStatus.completed:
        return 'Service completed successfully. Thank you!';
      case BookingStatus.cancelled:
        return 'This booking request was cancelled.';
    }
  }
}

// ─────────────────────────────────────────────────────
// IN-APP NOTIFICATION MODEL
// ─────────────────────────────────────────────────────

class LocalProNotification {
  final String id;
  final String title;
  final String message;
  final BookingStatus status;
  final String bookingId;
  final DateTime createdAt;
  final bool isRead;

  const LocalProNotification({
    required this.id,
    required this.title,
    required this.message,
    required this.status,
    required this.bookingId,
    required this.createdAt,
    this.isRead = false,
  });

  factory LocalProNotification.fromFirestore(String id, Map<String, dynamic> data) {
    return LocalProNotification(
      id: id,
      title: data['title'] as String? ?? 'Booking Update',
      message: data['message'] as String? ?? '',
      status: BookingStatusExtension.parse(data['status'] as String?),
      bookingId: data['bookingId'] as String? ?? '',
      createdAt: (data['createdAt'] is Timestamp)
          ? (data['createdAt'] as Timestamp).toDate()
          : DateTime.now(),
      isRead: data['isRead'] as bool? ?? false,
    );
  }
}

// ─────────────────────────────────────────────────────
// NOTIFICATION SERVICE
// ─────────────────────────────────────────────────────

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  bool get _isReady => Firebase.apps.isNotEmpty;

  /// Initialize FCM permissions and token. Call once after Firebase.initializeApp().
  Future<void> initialize() async {
    if (!_isReady) return;
    try {
      final fcm = FirebaseMessaging.instance;

      // Request notification permissions
      await fcm.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      // Get FCM token and save to Firestore for current user
      final token = await fcm.getToken();
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid != null && token != null) {
        await _saveFcmToken(uid, token);
      }

      debugPrint('NotificationService: Initialized. FCM Token: $token');
    } catch (e) {
      debugPrint('NotificationService: Init error (non-fatal) — $e');
    }
  }

  /// Call after a user signs in to attach their FCM token
  Future<void> updateFcmTokenForUser(String uid) async {
    if (!_isReady) return;
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null) await _saveFcmToken(uid, token);
    } catch (e) {
      debugPrint('NotificationService: FCM token update error — $e');
    }
  }

  Future<void> _saveFcmToken(String uid, String token) async {
    try {
      await FirebaseFirestore.instance.collection('users').doc(uid).set({
        'fcmToken': token,
        'fcmTokenUpdatedAt': FieldValue.serverTimestamp(),
        'platform': defaultTargetPlatform.name,
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('NotificationService: Notice - could not save FCM token ($e)');
    }
  }

  // ═══════════════════════════════════════════════
  // BOOKING FSM — STATE TRANSITIONS & NOTIFICATIONS
  // ═══════════════════════════════════════════════

  /// Dispatch notification to user for status change
  Future<bool> sendNotificationForStatus({
    required String uid,
    required String bookingId,
    required BookingStatus newStatus,
  }) async {
    if (!_isReady || uid.isEmpty) return false;
    try {
      await _writeNotification(uid: uid, bookingId: bookingId, status: newStatus);
      return true;
    } catch (e) {
      debugPrint('NotificationService: sendNotificationForStatus error — $e');
      return false;
    }
  }

  Future<bool> cancelBooking({required String bookingId, required String customerUid}) async {
    if (!_isReady) return false;
    try {
      await FirebaseFirestore.instance.collection('bookings').doc(bookingId).update({
        'status': BookingStatus.cancelled.value,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      await _writeNotification(uid: customerUid, bookingId: bookingId, status: BookingStatus.cancelled);
      return true;
    } catch (e) {
      debugPrint('NotificationService: cancelBooking error — $e');
      return false;
    }
  }

  Future<void> _writeNotification({
    required String uid,
    required String bookingId,
    required BookingStatus status,
  }) async {
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('notifications')
          .add({
        'bookingId': bookingId,
        'status': status.value,
        'title': status.displayTitle,
        'message': status.displayMessage,
        'isRead': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('NotificationService: _writeNotification error — $e');
    }
  }

  // ═══════════════════════════════════════════════
  // REAL-TIME STREAMS
  // ═══════════════════════════════════════════════

  Stream<List<LocalProNotification>> getUserNotificationsStream(String? uid) {
    if (!_isReady || uid == null || uid.isEmpty || uid == 'guest') {
      return Stream.value([]);
    }
    return FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('notifications')
        .orderBy('createdAt', descending: true)
        .limit(50)
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => LocalProNotification.fromFirestore(d.id, d.data()))
            .toList());
  }

  Stream<int> getUnreadCountStream(String? uid) {
    if (!_isReady || uid == null || uid.isEmpty || uid == 'guest') {
      return Stream.value(0);
    }
    return FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('notifications')
        .where('isRead', isEqualTo: false)
        .snapshots()
        .map((s) => s.docs.length);
  }

  Future<void> markNotificationRead({required String uid, required String notificationId}) async {
    if (!_isReady) return;
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('notifications')
          .doc(notificationId)
          .update({'isRead': true});
    } catch (e) {
      debugPrint('NotificationService: markRead error — $e');
    }
  }

  Future<void> markAllRead(String uid) async {
    if (!_isReady || uid.isEmpty) return;
    try {
      final snap = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('notifications')
          .where('isRead', isEqualTo: false)
          .get();
      for (final doc in snap.docs) {
        await doc.reference.update({'isRead': true});
      }
    } catch (e) {
      debugPrint('NotificationService: markAllRead error — $e');
    }
  }

  Future<void> sendTestNotification(String uid) async {
    try {
      final status = BookingStatus.accepted;
      await _writeNotification(
        uid: uid,
        bookingId: 'alert_${DateTime.now().millisecondsSinceEpoch}',
        status: status,
      );
    } catch (e) {
      debugPrint('NotificationService: sendTestNotification error — $e');
    }
  }
}
