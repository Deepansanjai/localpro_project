import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import '../services/notification_service.dart';
import '../models/localpro_models.dart';

/// Wraps the app shell and shows animated slide-in banners
/// whenever a new notification arrives in Firestore.
class NotificationOverlay extends StatefulWidget {
  final Widget child;

  const NotificationOverlay({super.key, required this.child});

  @override
  State<NotificationOverlay> createState() => _NotificationOverlayState();
}

class _NotificationOverlayState extends State<NotificationOverlay>
    with SingleTickerProviderStateMixin {
  StreamSubscription<List<LocalProNotification>>? _sub;
  LocalProNotification? _activeNotification;
  late final AnimationController _animController;
  late final Animation<Offset> _slideAnimation;
  Timer? _dismissTimer;

  /// Track the most recent notification id we've shown to avoid re-showing
  String? _lastShownId;

  @override
  void initState() {
    super.initState();

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, -1.5),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _animController, curve: Curves.easeOutBack));

    // Subscribe to notifications after first frame
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _subscribeToNotifications();
    });
  }

  void _subscribeToNotifications() {
    if (Firebase.apps.isEmpty) return;

    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    _sub = NotificationService()
        .getUserNotificationsStream(uid)
        .listen((notifications) {
      if (notifications.isEmpty) return;

      // Get the newest unread notification
      final unread = notifications.where((n) => !n.isRead).toList();
      if (unread.isEmpty) return;

      final newest = unread.first;
      // Only show if we haven't shown this one before
      if (newest.id == _lastShownId) return;

      _showBanner(newest);
    });
  }

  void _showBanner(LocalProNotification notification) {
    if (!mounted) return;
    setState(() {
      _activeNotification = notification;
      _lastShownId = notification.id;
    });

    _animController.forward(from: 0);

    // Auto-dismiss after 4 seconds
    _dismissTimer?.cancel();
    _dismissTimer = Timer(const Duration(seconds: 4), _dismissBanner);
  }

  void _dismissBanner() {
    if (!mounted) return;
    _animController.reverse().then((_) {
      if (mounted) {
        setState(() => _activeNotification = null);
      }
    });

    // Mark as read in Firestore
    final uid = Firebase.apps.isNotEmpty
        ? FirebaseAuth.instance.currentUser?.uid
        : null;
    if (uid != null && _activeNotification != null) {
      NotificationService().markNotificationRead(
        uid: uid,
        notificationId: _activeNotification!.id,
      );
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    _dismissTimer?.cancel();
    _animController.dispose();
    super.dispose();
  }

  Color _getBannerColor(BookingStatus status) {
    switch (status) {
      case BookingStatus.requested:
        return const Color(0xFFD97706); // amber
      case BookingStatus.accepted:
        return const Color(0xFF059669); // green
      case BookingStatus.rejected:
        return const Color(0xFFDC2626); // red
      case BookingStatus.onTheWay:
        return const Color(0xFF2563EB); // blue
      case BookingStatus.arrived:
        return const Color(0xFF059669); // green
      case BookingStatus.inService:
        return const Color(0xFF7C3AED); // purple
      case BookingStatus.finished:
      case BookingStatus.completed:
        return const Color(0xFF16A34A); // emerald
      case BookingStatus.cancelled:
        return const Color(0xFFDC2626); // red
    }
  }

  IconData _getBannerIcon(BookingStatus status) {
    switch (status) {
      case BookingStatus.requested: return Icons.hourglass_top_rounded;
      case BookingStatus.accepted:  return Icons.check_circle_rounded;
      case BookingStatus.rejected:  return Icons.cancel_rounded;
      case BookingStatus.onTheWay:  return Icons.directions_car_rounded;
      case BookingStatus.arrived:   return Icons.pin_drop_rounded;
      case BookingStatus.inService: return Icons.build_circle_rounded;
      case BookingStatus.finished:  return Icons.task_alt_rounded;
      case BookingStatus.completed: return Icons.star_rounded;
      case BookingStatus.cancelled: return Icons.cancel_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,

        if (_activeNotification != null)
          Positioned(
            top: MediaQuery.of(context).padding.top + 8,
            left: 16,
            right: 16,
            child: SlideTransition(
              position: _slideAnimation,
              child: _NotificationBanner(
                notification: _activeNotification!,
                bannerColor: _getBannerColor(_activeNotification!.status),
                icon: _getBannerIcon(_activeNotification!.status),
                onDismiss: _dismissBanner,
              ),
            ),
          ),
      ],
    );
  }
}

/// The actual banner card widget
class _NotificationBanner extends StatelessWidget {
  final LocalProNotification notification;
  final Color bannerColor;
  final IconData icon;
  final VoidCallback onDismiss;

  const _NotificationBanner({
    required this.notification,
    required this.bannerColor,
    required this.icon,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      elevation: 12,
      borderRadius: BorderRadius.circular(18),
      shadowColor: bannerColor.withValues(alpha: 0.4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: LinearGradient(
            colors: [bannerColor, bannerColor.withValues(alpha: 0.85)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: Colors.white, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    notification.title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    notification.message,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.9),
                      fontSize: 12,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            GestureDetector(
              onTap: onDismiss,
              child: Icon(Icons.close_rounded,
                  color: Colors.white.withValues(alpha: 0.8), size: 20),
            ),
          ],
        ),
      ),
    );
  }
}
