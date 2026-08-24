import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../core/models/localpro_models.dart';
import '../../../core/constants/service_category_constants.dart';
import '../../../core/widgets/professional_avatar.dart';
import '../../../core/services/localpro_api_service.dart';
import '../../../core/services/firebase_metrics_service.dart';
import '../../../core/services/session_persistence_service.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/widgets/backend_diagnostic_widget.dart';
import 'ai_problem_description_screen.dart';
import 'best_matches_screen.dart';
import 'customer_location_picker_screen.dart';
import 'track_booking_screen.dart';
import 'find_pro_screen.dart';

class CustomerHomeScreen extends StatefulWidget {
  final VoidCallback? onOpenProfile;

  const CustomerHomeScreen({super.key, this.onOpenProfile});

  @override
  State<CustomerHomeScreen> createState() => _CustomerHomeScreenState();
}

class _CustomerHomeScreenState extends State<CustomerHomeScreen> {
  final TextEditingController _searchController = TextEditingController();

  final List<ServiceCategory> _categories = ServiceCategoryConstants.allCategories;

  String _userLocationHeader = 'Set My Location';
  late final Stream<QuerySnapshot<Map<String, dynamic>>?> _workersStream;
  late final Future<List<Map<String, dynamic>>> _localWorkersFuture;

  @override
  void initState() {
    super.initState();
    _workersStream = FirebaseMetricsService().getRealtimeWorkersStream();
    _localWorkersFuture = SessionPersistenceService.instance.getRegisteredWorkersLocally();
    _loadUserLocationHeader();
  }

  Future<void> _loadUserLocationHeader() async {
    final user = FirebaseAuth.instance.currentUser;
    final uid = user?.uid ?? 'guest';

    // 1. Check profile location from SessionPersistenceService
    final fields = await SessionPersistenceService.instance.getUserProfileFields(uid);
    String loc = fields['location'] ?? '';

    // 2. Check saved user addresses from Firebase or local state
    if (loc.isEmpty && uid != 'guest') {
      final addrs = await FirebaseMetricsService().getUserAddresses(uid);
      if (addrs.isNotEmpty) {
        loc = addrs.first['fullAddress'] as String? ?? addrs.first['label'] as String? ?? '';
      }
    }

    if (loc.isEmpty) {
      loc = 'Set My Location';
    }

    if (mounted) {
      setState(() {
        _userLocationHeader = loc;
      });
    }
  }

  void _showNotificationCenterModal(BuildContext context, String uid) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.65,
        maxChildSize: 0.9,
        builder: (_, scrollCtrl) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 12, 12),
              child: Row(
                children: [
                  const Icon(Icons.notifications_active, color: Color(0xFF0B1953)),
                  const SizedBox(width: 8),
                  const Text('Notifications & Alerts', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const Spacer(),
                  TextButton(
                    onPressed: () async {
                      await NotificationService().markAllRead(uid);
                    },
                    child: const Text('Mark all read', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: StreamBuilder<List<LocalProNotification>>(
                stream: NotificationService().getUserNotificationsStream(uid),
                builder: (context, snapshot) {
                  final notifications = snapshot.data ?? [];
                  if (notifications.isEmpty) {
                    return Container(
                      padding: const EdgeInsets.all(24),
                      alignment: Alignment.center,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.notifications_none, size: 48, color: Color(0xFF94A3B8)),
                          const SizedBox(height: 12),
                          const Text(
                            'No notifications yet',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF0F172A)),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Booking updates, worker status, and service alerts will appear here.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                          ),
                          const SizedBox(height: 16),
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF0B1953),
                              foregroundColor: Colors.white,
                            ),
                            icon: const Icon(Icons.send_outlined, size: 16),
                            label: const Text('Send Test Alert API'),
                            onPressed: () async {
                              await NotificationService().sendTestNotification(uid);
                            },
                          ),
                        ],
                      ),
                    );
                  }

                  return ListView.separated(
                    controller: scrollCtrl,
                    padding: const EdgeInsets.all(16),
                    itemCount: notifications.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final item = notifications[index];
                      return Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: item.isRead ? Colors.white : const Color(0xFFEFF6FF),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: item.isRead ? const Color(0xFFE2E8F0) : const Color(0xFFBFDBFE)),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CircleAvatar(
                              radius: 18,
                              backgroundColor: item.isRead ? const Color(0xFFF1F5F9) : const Color(0xFF2563EB),
                              child: Icon(
                                Icons.notifications,
                                size: 18,
                                color: item.isRead ? const Color(0xFF64748B) : Colors.white,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          item.title,
                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0F172A)),
                                        ),
                                      ),
                                      Text(
                                        '${item.createdAt.hour}:${item.createdAt.minute.toString().padLeft(2, '0')}',
                                        style: const TextStyle(fontSize: 10, color: Color(0xFF94A3B8)),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    item.message,
                                    style: const TextStyle(fontSize: 12, color: Color(0xFF475569)),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final apiService = context.watch<LocalProApiService>();

    return Scaffold(
      backgroundColor: LocalProColors.surface,
      appBar: AppBar(
        titleSpacing: 16,
        title: GestureDetector(
          onTap: () async {
            final user = FirebaseAuth.instance.currentUser;
            final uid = user?.uid ?? 'user_123';
            final selectedAddr = await Navigator.push<UserAddress>(
              context,
              MaterialPageRoute(
                builder: (_) => CustomerLocationPickerScreen(userId: uid),
              ),
            );
            if (selectedAddr != null && mounted) {
              await SessionPersistenceService.instance.saveUserProfileFields(
                uid: uid,
                location: selectedAddr.formattedAddress,
              );
              setState(() {
                _userLocationHeader = selectedAddr.formattedAddress;
              });
            } else {
              _loadUserLocationHeader();
            }
          },
          child: Row(
            children: [
              const Icon(Icons.location_on, color: LocalProColors.primary, size: 24),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'LocalPro',
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                          ),
                    ),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            _userLocationHeader,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                  color: LocalProColors.onSurfaceVariant,
                                  fontWeight: FontWeight.bold,
                                ),
                          ),
                        ),
                        const Icon(Icons.arrow_drop_down, size: 16, color: LocalProColors.primary),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          Builder(
            builder: (ctx) {
              final user = FirebaseAuth.instance.currentUser;
              final uid = user?.uid ?? 'guest';
              return StreamBuilder<int>(
                stream: NotificationService().getUnreadCountStream(uid),
                builder: (context, snapshot) {
                  final unreadCount = snapshot.data ?? 0;
                  return Stack(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.notifications_outlined, color: LocalProColors.onSurfaceVariant),
                        onPressed: () => _showNotificationCenterModal(context, uid),
                      ),
                      if (unreadCount > 0)
                        Positioned(
                          right: 8,
                          top: 8,
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: const BoxDecoration(
                              color: LocalProColors.error,
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              '$unreadCount',
                              style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              );
            },
          ),
          GestureDetector(
            onTap: widget.onOpenProfile,
            child: const Padding(
              padding: EdgeInsets.only(right: 16),
              child: ProfessionalAvatar(
                name: 'User',
                radius: 18,
              ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Welcome Header
            Builder(
              builder: (context) {
                final currentUser = FirebaseAuth.instance.currentUser;
                final userName = (currentUser?.displayName != null && currentUser!.displayName!.isNotEmpty)
                    ? currentUser.displayName!.split(' ').first
                    : (currentUser?.email != null ? currentUser!.email!.split('@').first : 'Customer');
                return Text(
                  'Good morning, $userName',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: LocalProColors.onSurface,
                      ),
                );
              },
            ),
            const SizedBox(height: 8),
            const BackendDiagnosticWidget(),
            const SizedBox(height: 12),

            // Search Box
            Container(
              decoration: BoxDecoration(
                color: LocalProColors.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(LocalProRadii.pill),
                boxShadow: LocalProShadows.card,
              ),
              child: TextField(
                controller: _searchController,
                decoration: const InputDecoration(
                  hintText: 'Search PRO Professionals (e.g. Plumber, Electrician...)',
                  prefixIcon: Icon(Icons.search, color: LocalProColors.primary),
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                ),
                onSubmitted: (query) {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => FindProScreen(initialQuery: query.trim()),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 24),

            // AI Problem Hero Banner ("Describe My Problem")
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: LocalProColors.primaryContainer,
                borderRadius: BorderRadius.circular(LocalProRadii.xl),
                boxShadow: LocalProShadows.elevatedCard,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.auto_awesome, color: LocalProColors.primaryFixed, size: 22),
                      const SizedBox(width: 8),
                      Text(
                        'Describe My Problem',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    "Tell us what's wrong and LocalPro AI will find the right professional.",
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: LocalProColors.primaryFixedDim,
                        ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: LocalProColors.surfaceContainerLowest,
                        foregroundColor: LocalProColors.primary,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(LocalProRadii.md),
                        ),
                      ),
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const AiProblemDescriptionScreen(),
                          ),
                        );
                      },
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.auto_awesome, size: 18),
                          SizedBox(width: 8),
                          Text('Use AI Assistant', style: TextStyle(fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),

            // Categories Section
            Text(
              'Categories',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 14),

            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 0.78,
              ),
              itemCount: _categories.length,
              itemBuilder: (context, index) {
                final cat = _categories[index];
                return InkWell(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => BestMatchesScreen(
                          category: cat.name,
                          categoryId: cat.id,
                        ),
                      ),
                    );
                  },
                  borderRadius: BorderRadius.circular(LocalProRadii.lg),
                  child: Container(
                    decoration: BoxDecoration(
                      color: LocalProColors.surfaceContainerLowest,
                      borderRadius: BorderRadius.circular(LocalProRadii.lg),
                      boxShadow: LocalProShadows.card,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CircleAvatar(
                          radius: 20,
                          backgroundColor: LocalProColors.primaryFixed,
                          child: Icon(cat.icon, color: LocalProColors.primary, size: 20),
                        ),
                        const SizedBox(height: 6),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2.0),
                          child: Text(
                            cat.name,
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                  color: LocalProColors.onSurfaceVariant,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 11,
                                ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 24),

            // Emergency Banner
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: LocalProColors.errorContainer,
                borderRadius: BorderRadius.circular(LocalProRadii.xl),
                border: Border.all(color: LocalProColors.error.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  const CircleAvatar(
                    radius: 20,
                    backgroundColor: LocalProColors.error,
                    child: Icon(Icons.warning_amber_rounded, color: Colors.white, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Need help right now?',
                          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: LocalProColors.onErrorContainer,
                              ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          'Immediate response for urgent issues.',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                fontSize: 11,
                                color: LocalProColors.onErrorContainer.withValues(alpha: 0.9),
                              ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFD32F2F),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      minimumSize: const Size(0, 36),
                      textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const FindProScreen(),
                        ),
                      );
                    },
                    child: const Text('Find Pro'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),

            // Recommended Professionals Section
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Recommended Professionals',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                TextButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const BestMatchesScreen(category: 'All'),
                      ),
                    );
                  },
                  child: const Text(
                    'View All',
                    style: TextStyle(color: LocalProColors.primary, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            SizedBox(
              height: 220,
              child: FutureBuilder<List<Map<String, dynamic>>>(
                future: _localWorkersFuture,
                builder: (context, localWorkersSnap) {
                  final localWorkers = localWorkersSnap.data ?? [];

                  return StreamBuilder<QuerySnapshot<Map<String, dynamic>>?>(
                    stream: _workersStream,
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        debugPrint('[LOCALPRO] FIRESTORE LISTENER ERROR: ${snapshot.error}');
                        return Container(
                          padding: const EdgeInsets.all(12),
                          margin: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF2F2),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFFCA5A5)),
                          ),
                          child: Text(
                            '[LOCALPRO] FIRESTORE LISTENER ERROR: ${snapshot.error}',
                            style: const TextStyle(color: Color(0xFF991B1B), fontSize: 11, fontFamily: 'monospace'),
                          ),
                        );
                      }

                      final firestoreDocs = snapshot.data?.docs;
                      debugPrint('[LOCALPRO] FIRESTORE SNAPSHOT RECEIVED (Document count: ${firestoreDocs?.length ?? 0})');

                      final List<Map<String, dynamic>> remoteWorkers = firestoreDocs != null
                          ? firestoreDocs.map((d) => {'id': d.id, 'uid': d.id, ...d.data()}).toList()
                          : [];

                      final remoteMap = <String, Map<String, dynamic>>{};
                      for (var item in remoteWorkers) {
                        final id = item['id'] as String? ?? item['uid'] as String? ?? '';
                        final name = item['name'] as String? ?? '';
                        final key = id.isNotEmpty ? id : name;
                        if (key.isNotEmpty) {
                          remoteMap[key] = Map<String, dynamic>.from(item);
                        }
                      }

                      final Map<String, Map<String, dynamic>> mergedMap = {};

                      for (var item in localWorkers) {
                        final id = item['id'] as String? ?? item['uid'] as String? ?? '';
                        final name = item['name'] as String? ?? '';
                        final key = id.isNotEmpty ? id : name;
                        if (key.isNotEmpty) {
                          if (remoteMap.containsKey(key)) {
                            final merged = Map<String, dynamic>.from(item);
                            merged.addAll(remoteMap[key]!);
                            merged['activeBookingId'] = remoteMap[key]!['activeBookingId'] as String? ?? '';
                            merged['isAvailable'] = remoteMap[key]!['isAvailable'] == true || remoteMap[key]!['isOnline'] == true;
                            merged['isOnline'] = remoteMap[key]!['isOnline'] == true || remoteMap[key]!['isAvailable'] == true;
                            mergedMap[key] = merged;
                          } else {
                            mergedMap[key] = Map<String, dynamic>.from(item);
                          }
                        }
                      }

                      for (var entry in remoteMap.entries) {
                        if (!mergedMap.containsKey(entry.key)) {
                          mergedMap[entry.key] = entry.value;
                        }
                      }

                      final workersList = mergedMap.values.where((w) {
                        final isAvail = w['isAvailable'] == true || w['isAvailable'] == 'true';
                        final isOnline = w['isOnline'] == true || w['isOnline'] == 'true';
                        final activeBookingId = w['activeBookingId'] as String? ?? '';
                        return (isAvail || isOnline) && activeBookingId.isEmpty;
                      }).toList();

                      final custUid = FirebaseAuth.instance.currentUser?.uid ?? 'cust_session';
                      debugPrint('[LOCALPRO] CUSTOMER PROFESSIONAL LISTENER ACTIVE');
                      debugPrint('[LOCALPRO] Customer UID: $custUid');
                      debugPrint('[LOCALPRO] Online professionals received: ${workersList.length}');
                      for (final w in workersList) {
                        debugPrint('[LOCALPRO] Pro UID: ${w['id'] ?? w['uid']}, category: ${w['category']}, isOnline: ${w['isOnline']}, isAvailable: ${w['isAvailable']}, lastSeenAt: ${w['lastSeenAt']}');
                      }

                      if (snapshot.connectionState == ConnectionState.waiting && workersList.isEmpty) {
                        return const Center(child: CircularProgressIndicator());
                      }

                      if (workersList.isEmpty) {
                        return Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.location_off_outlined, size: 40, color: Colors.grey.shade400),
                              const SizedBox(height: 8),
                              const Text(
                                'No online professionals nearby right now',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF0F172A)),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Service professionals will appear here live when they switch their GPS toggle to Online.',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                              ),
                            ],
                          ),
                        );
                      }

                      return ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: workersList.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 14),
                        itemBuilder: (context, index) {
                      final pro = workersList[index];
                      final name = pro['name']?.toString() ?? pro['fullName']?.toString() ?? 'Professional';
                      final title = pro['title']?.toString() ?? 'Service Expert';
                      final photoUrl = pro['profilePhotoUrl']?.toString() ??
                          pro['photoUrl']?.toString() ??
                          pro['avatarUrl']?.toString() ??
                          '';
                      final rating = (pro['rating'] is num) ? (pro['rating'] as num).toDouble() : 0.0;
                      final bool isPro = rating >= 4.5;
                      final category = pro['category']?.toString() ?? 'General';
                      final distance = (pro['distanceKm'] is num) ? '${pro['distanceKm']} km away' : '1.5 km away';

                      return Container(
                        width: 270,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: LocalProColors.surfaceContainerLowest,
                          borderRadius: BorderRadius.circular(LocalProRadii.xl),
                          border: Border.all(color: LocalProColors.surfaceContainerHighest),
                          boxShadow: LocalProShadows.card,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                ProfessionalAvatar(
                                  photoUrl: photoUrl,
                                  name: name,
                                  radius: 24,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        name,
                                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                                              fontWeight: FontWeight.bold,
                                            ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      Text(
                                        title,
                                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                              fontSize: 12,
                                            ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: isPro ? const Color(0xFFDCFCE7) : LocalProColors.tertiaryFixed,
                                    borderRadius: BorderRadius.circular(LocalProRadii.pill),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        isPro ? Icons.star : Icons.verified,
                                        size: 13,
                                        color: isPro ? const Color(0xFF15803D) : LocalProColors.onTertiaryFixedVariant,
                                      ),
                                      const SizedBox(width: 2),
                                      Text(
                                        isPro ? 'PRO ⚡' : 'VERIFIED',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                          color: isPro ? const Color(0xFF15803D) : LocalProColors.onTertiaryFixedVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const Spacer(),
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: LocalProColors.surfaceContainerLow,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.star, size: 14, color: Colors.amber),
                                      const SizedBox(width: 4),
                                      Text(
                                        rating > 0.0 ? rating.toStringAsFixed(1) : 'New',
                                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: LocalProColors.surfaceContainerLow,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(Icons.location_on_outlined, size: 14, color: LocalProColors.primary),
                                        const SizedBox(width: 4),
                                        Flexible(
                                          child: Text(
                                            distance,
                                            style: const TextStyle(fontSize: 11, color: LocalProColors.onSurfaceVariant),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            SizedBox(
                              width: double.infinity,
                              height: 36,
                              child: OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  padding: EdgeInsets.zero,
                                ),
                                onPressed: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => BestMatchesScreen(category: category),
                                    ),
                                  );
                                },
                                child: const Text('View Profile', style: TextStyle(fontSize: 12)),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  );
                },
              );
            },
          ),
        ),

            () {
              final activeJobs = apiService.activeBookings
                  .where((b) => b.status != BookingStatus.cancelled && b.status != BookingStatus.completed)
                  .toList();
              if (activeJobs.isEmpty) return const SizedBox.shrink();
              final currentJob = activeJobs.first;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 28),
                  Text(
                    'Active Booking',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 12),
                  InkWell(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => TrackBookingScreen(job: currentJob),
                        ),
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: LocalProColors.primaryContainer,
                        borderRadius: BorderRadius.circular(LocalProRadii.xl),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 20,
                            backgroundImage: NetworkImage(currentJob.workerAvatar),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  currentJob.workerName,
                                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                                ),
                                Text(
                                  currentJob.status.displayName,
                                  style: const TextStyle(color: LocalProColors.primaryFixedDim, fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.arrow_forward_ios, color: Colors.white, size: 16),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            }(),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }
}
