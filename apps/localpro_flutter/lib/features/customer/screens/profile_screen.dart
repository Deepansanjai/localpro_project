import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/widgets/localpro_logo.dart';
import '../../../core/widgets/professional_avatar.dart';
import '../../../core/services/firebase_metrics_service.dart';
import '../../../core/services/session_persistence_service.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/services/location_service.dart';
import '../../../core/models/localpro_models.dart';

class ProfileScreen extends StatefulWidget {
  final VoidCallback? onSwitchRole;
  final VoidCallback? onLogout;

  const ProfileScreen({
    super.key,
    this.onSwitchRole,
    this.onLogout,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _isEditing = false;
  bool _isSaving = false;

  String _localName = '';
  String _localAge = '';
  String _localDob = '';
  String _localEmail = '';
  String _localPhone = '';
  String _localLocation = '';

  final _nameCtrl = TextEditingController();
  final _ageCtrl = TextEditingController();
  final _dobCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _locationCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadLocalProfileFields();
  }

  Future<void> _loadLocalProfileFields() async {
    String uid = 'guest';
    try {
      if (Firebase.apps.isNotEmpty) {
        uid = FirebaseAuth.instance.currentUser?.uid ?? 'guest';
      }
    } catch (_) {}
    final fields = await SessionPersistenceService.instance.getUserProfileFields(uid);
    if (mounted) {
      setState(() {
        if (fields['name']?.isNotEmpty == true) _localName = fields['name']!;
        if (fields['age']?.isNotEmpty == true) _localAge = fields['age']!;
        if (fields['dob']?.isNotEmpty == true) _localDob = fields['dob']!;
        if (fields['email']?.isNotEmpty == true) _localEmail = fields['email']!;
        if (fields['phone']?.isNotEmpty == true) _localPhone = fields['phone']!;
        if (fields['location']?.isNotEmpty == true) _localLocation = fields['location']!;
      });
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _ageCtrl.dispose();
    _dobCtrl.dispose();
    _phoneCtrl.dispose();
    _locationCtrl.dispose();
    super.dispose();
  }

  void _enterEditMode({
    required String name,
    required String age,
    required String dob,
    required String phone,
    required String location,
  }) {
    _nameCtrl.text = name;
    _ageCtrl.text = age;
    _dobCtrl.text = dob;
    _phoneCtrl.text = phone;
    _locationCtrl.text = location;
    setState(() => _isEditing = true);
  }

  Future<void> _saveProfile(String uid) async {
    final name = _nameCtrl.text.trim();
    final age = _ageCtrl.text.trim();
    final dob = _dobCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();
    final location = _locationCtrl.text.trim();

    setState(() {
      _isSaving = true;
      if (name.isNotEmpty) _localName = name;
      if (age.isNotEmpty) _localAge = age;
      if (dob.isNotEmpty) _localDob = dob;
      _localPhone = phone;
      _localLocation = location;
    });

    await FirebaseMetricsService().updateUserProfile(
      uid: uid,
      name: name.isEmpty ? null : name,
      age: age.isEmpty ? null : age,
      dob: dob.isEmpty ? null : dob,
      phone: phone,
      location: location,
    );

    setState(() { _isSaving = false; _isEditing = false; });
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: const Row(children: [
          Icon(Icons.check_circle, color: Colors.white),
          SizedBox(width: 8),
          Text('Profile information updated successfully!'),
        ]),
        backgroundColor: const Color(0xFF059669),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ));
    }
  }

  void _cancelEdit() => setState(() => _isEditing = false);

  // ── Addresses Sheet ──────────────────────────────────────────
  void _showAddressesSheet(BuildContext ctx, String uid) {
    showModalBottomSheet(
      context: ctx,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (stCtx, setSheetState) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.6,
          maxChildSize: 0.9,
          builder: (_, scrollCtrl) => Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 8, 0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Row(children: [
                      Icon(Icons.location_on, color: Color(0xFF0B1953)),
                      SizedBox(width: 8),
                      Text('Saved Addresses', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                    ]),
                    IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(sheetCtx)),
                  ],
                ),
              ),
              const Divider(),
              Expanded(
                child: FutureBuilder<List<Map<String, dynamic>>>(
                  future: SessionPersistenceService.instance.getUserAddressesLocally(uid),
                  builder: (context, localSnap) {
                    final localAddresses = localSnap.data ?? [];

                    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>?>(
                      stream: (Firebase.apps.isNotEmpty && uid.isNotEmpty && uid != 'guest')
                          ? FirebaseFirestore.instance.collection('users').doc(uid).collection('addresses').snapshots()
                          : Stream.value(null),
                      builder: (context, snap) {
                        final remoteDocs = snap.data?.docs ?? [];
                        final Map<String, Map<String, dynamic>> addressMap = {};

                        for (var item in localAddresses) {
                          final id = item['id'] as String? ?? 'addr_${item['label']}_${item['fullAddress']}';
                          addressMap[id] = item;
                        }

                        for (var doc in remoteDocs) {
                          final data = doc.data();
                          final id = doc.id;
                          addressMap[id] = {
                            'id': id,
                            'label': data['label'] as String? ?? 'Address',
                            'fullAddress': data['fullAddress'] as String? ?? '',
                          };
                        }

                        final combinedList = addressMap.values.toList();

                        if (combinedList.isEmpty) {
                          return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                            Icon(Icons.location_off_outlined, size: 48, color: Colors.grey.shade400),
                            const SizedBox(height: 12),
                            const Text('No saved addresses yet', style: TextStyle(color: Color(0xFF64748B))),
                          ]));
                        }

                        return ListView.separated(
                          controller: scrollCtrl,
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                          itemCount: combinedList.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 10),
                          itemBuilder: (_, i) {
                            final item = combinedList[i];
                            final id = item['id'] as String? ?? '';
                            final label = item['label'] as String? ?? 'Address';
                            final addr = item['fullAddress'] as String? ?? '';
                            return InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () async {
                                if (addr.isNotEmpty) {
                                  await SessionPersistenceService.instance.saveUserProfileFields(
                                    uid: uid,
                                    location: addr,
                                  );
                                  await FirebaseMetricsService().updateUserProfile(
                                    uid: uid,
                                    location: addr,
                                  );
                                  setSheetState(() {});
                                  if (ctx.mounted) {
                                    ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
                                      content: Text('Active service address set to: $addr'),
                                      backgroundColor: const Color(0xFF059669),
                                    ));
                                  }
                                }
                              },
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: const Color(0xFFE2E8F0)),
                                ),
                                child: Row(children: [
                                  CircleAvatar(
                                    radius: 18,
                                    backgroundColor: const Color(0xFFE0E7FF),
                                    child: Icon(label.toLowerCase().contains('home') ? Icons.home : Icons.business, color: const Color(0xFF4338CA), size: 18),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                                    if (addr.isNotEmpty) ...[
                                      const SizedBox(height: 2),
                                      Text(addr, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                                    ],
                                  ])),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
                                    onPressed: () async {
                                      await FirebaseMetricsService().deleteUserAddress(uid: uid, addressId: id);
                                      setSheetState(() {});
                                    },
                                  ),
                                ]),
                              ),
                            );
                          },
                        );
                      },
                    );
                  },
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(20, 8, 20, MediaQuery.of(sheetCtx).viewInsets.bottom + 20),
                child: SizedBox(width: double.infinity, height: 48,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0B1953), foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                    icon: const Icon(Icons.add_location_alt_outlined),
                    label: const Text('+ Add New Address', style: TextStyle(fontWeight: FontWeight.bold)),
                    onPressed: () => _showAddAddressDialog(ctx, uid, onAddressSaved: () => setSheetState(() {})),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showAddAddressDialog(BuildContext ctx, String uid, {VoidCallback? onAddressSaved}) {
    final labelCtrl = TextEditingController(text: 'Home');
    final addrCtrl = TextEditingController();
    bool isDetecting = false;

    showDialog(
      context: ctx,
      builder: (dCtx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: const Text('Add Saved Address'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF059669),
                  side: const BorderSide(color: Color(0xFF059669)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                icon: isDetecting
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF059669)))
                    : const Icon(Icons.my_location, size: 18),
                label: Text(isDetecting ? 'Detecting GPS...' : 'Detect Live GPS Location'),
                onPressed: isDetecting
                    ? null
                    : () async {
                        setDialogState(() => isDetecting = true);
                        final pos = await LocationService().getCurrentPosition();
                        if (pos != null) {
                          final addr = await LocationService().reverseGeocode(pos.latitude, pos.longitude);
                          setDialogState(() {
                            addrCtrl.text = addr.formattedAddress;
                            isDetecting = false;
                          });
                        } else {
                          setDialogState(() => isDetecting = false);
                          if (dialogCtx.mounted) {
                            ScaffoldMessenger.of(dialogCtx).showSnackBar(const SnackBar(
                              content: Text('Please enable GPS/Location Services on your device.'),
                              backgroundColor: Color(0xFFDC2626),
                            ));
                          }
                        }
                      },
              ),
              const SizedBox(height: 12),
              const Text('Label', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              TextField(controller: labelCtrl, decoration: const InputDecoration(hintText: 'e.g. Home, Office')),
              const SizedBox(height: 12),
              const Text('Full Address', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              TextField(controller: addrCtrl, maxLines: 2, decoration: const InputDecoration(hintText: 'Enter complete address or detect GPS above')),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dCtx), child: const Text('Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0B1953), foregroundColor: Colors.white),
              onPressed: () async {
                final label = labelCtrl.text.trim();
                final addr = addrCtrl.text.trim();
                if (addr.isNotEmpty) {
                  await FirebaseMetricsService().saveUserAddress(
                    uid: uid,
                    label: label.isEmpty ? 'Address' : label,
                    fullAddress: addr,
                  );
                  await SessionPersistenceService.instance.saveUserProfileFields(
                    uid: uid,
                    location: addr,
                  );
                  await FirebaseMetricsService().updateUserProfile(
                    uid: uid,
                    location: addr,
                  );
                  if (onAddressSaved != null) onAddressSaved();
                  if (mounted) {
                    Navigator.pop(dCtx);
                    ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Address saved successfully!')));
                  }
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  // ── Notification Preferences (overflow-safe) ────────────────
  void _showNotificationsPrefs(BuildContext ctx, String uid) {
    bool bookingAlerts = true;
    bool promoAlerts = true;
    bool smsAlerts = false;
    bool emailReceipts = true;
    bool isLoaded = false;

    showModalBottomSheet(
      context: ctx,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (modalCtx, setModalState) {
          if (!isLoaded) {
            SharedPreferences.getInstance().then((prefs) {
              setModalState(() {
                bookingAlerts = prefs.getBool('notif_pref_${uid}_bookingAlerts') ?? true;
                promoAlerts = prefs.getBool('notif_pref_${uid}_promoAlerts') ?? true;
                smsAlerts = prefs.getBool('notif_pref_${uid}_smsAlerts') ?? false;
                emailReceipts = prefs.getBool('notif_pref_${uid}_emailReceipts') ?? true;
                isLoaded = true;
              });
            });
          }

          return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
            stream: Firebase.apps.isNotEmpty
                ? FirebaseFirestore.instance.collection('users').doc(uid).collection('settings').doc('notifications').snapshots()
                : const Stream.empty(),
            builder: (context, snap) {
              if (snap.hasData && snap.data?.data() != null) {
                final data = snap.data!.data()!;
                if (data['bookingAlerts'] is bool) bookingAlerts = data['bookingAlerts'] as bool;
                if (data['promoAlerts'] is bool) promoAlerts = data['promoAlerts'] as bool;
                if (data['smsAlerts'] is bool) smsAlerts = data['smsAlerts'] as bool;
                if (data['emailReceipts'] is bool) emailReceipts = data['emailReceipts'] as bool;
              }

              return SafeArea(
                child: SingleChildScrollView(
                  child: Padding(
                    padding: EdgeInsets.only(bottom: MediaQuery.of(sheetCtx).viewInsets.bottom),
                    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 20, 8, 0),
                        child: Row(children: [
                          const Icon(Icons.notifications_active, color: Color(0xFF0B1953)),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'Notification Preferences',
                              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(sheetCtx)),
                        ]),
                      ),
                      const Divider(),
                      SwitchListTile(
                        activeThumbColor: const Color(0xFF0B1953),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
                        title: const Text('Booking Status Updates', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                        subtitle: const Text('Alerts when worker accepts or arrives', style: TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                        value: bookingAlerts,
                        onChanged: (val) {
                          setModalState(() => bookingAlerts = val);
                          FirebaseMetricsService().updateNotificationPreferences(uid: uid, preferences: {'bookingAlerts': val});
                        },
                      ),
                      SwitchListTile(
                        activeThumbColor: const Color(0xFF0B1953),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
                        title: const Text('Promotional Offers & Deals', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                        subtitle: const Text('Exclusive discounts on home services', style: TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                        value: promoAlerts,
                        onChanged: (val) {
                          setModalState(() => promoAlerts = val);
                          FirebaseMetricsService().updateNotificationPreferences(uid: uid, preferences: {'promoAlerts': val});
                        },
                      ),
                      SwitchListTile(
                        activeThumbColor: const Color(0xFF0B1953),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
                        title: const Text('SMS Notifications', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                        subtitle: const Text('Text reminders for upcoming bookings', style: TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                        value: smsAlerts,
                        onChanged: (val) {
                          setModalState(() => smsAlerts = val);
                          FirebaseMetricsService().updateNotificationPreferences(uid: uid, preferences: {'smsAlerts': val});
                        },
                      ),
                      SwitchListTile(
                        activeThumbColor: const Color(0xFF0B1953),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
                        title: const Text('Email Receipts & Invoices', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                        subtitle: const Text('Digital receipts sent to your email', style: TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                        value: emailReceipts,
                        onChanged: (val) {
                          setModalState(() => emailReceipts = val);
                          FirebaseMetricsService().updateNotificationPreferences(uid: uid, preferences: {'emailReceipts': val});
                        },
                      ),
                      const SizedBox(height: 20),
                    ]),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  // ── Notification History Panel ───────────────────────────────
  void _showNotificationsPanel(BuildContext ctx, String uid) {
    showModalBottomSheet(
      context: ctx,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sheetCtx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.9,
        builder: (_, scrollCtrl) => Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 8, 0),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              const Row(children: [
                Icon(Icons.notifications, color: Color(0xFF0B1953)),
                SizedBox(width: 8),
                Text('My Notifications', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              ]),
              IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(sheetCtx)),
            ]),
          ),
          const Divider(),
          Expanded(
            child: StreamBuilder<List<LocalProNotification>>(
              stream: NotificationService().getUserNotificationsStream(uid),
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
                final notifications = snap.data ?? [];
                if (notifications.isEmpty) {
                  return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.notifications_off_outlined, size: 48, color: Colors.grey.shade400),
                    const SizedBox(height: 12),
                    const Text('No notifications yet', style: TextStyle(color: Color(0xFF64748B))),
                  ]));
                }
                return ListView.builder(
                  controller: scrollCtrl,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  itemCount: notifications.length,
                  itemBuilder: (_, i) => _buildNotificationTile(notifications[i], uid),
                );
              },
            ),
          ),
        ]),
      ),
    );
  }

  Widget _buildNotificationTile(LocalProNotification n, String uid) {
    final colorMap = {
      BookingStatus.requested: const Color(0xFFD97706),
      BookingStatus.accepted: const Color(0xFF059669),
      BookingStatus.rejected: const Color(0xFFDC2626),
      BookingStatus.onTheWay: const Color(0xFF2563EB),
      BookingStatus.arrived: const Color(0xFF059669),
      BookingStatus.inService: const Color(0xFF7C3AED),
      BookingStatus.finished: const Color(0xFF16A34A),
      BookingStatus.completed: const Color(0xFF7C3AED),
      BookingStatus.cancelled: const Color(0xFFDC2626),
    };
    final color = colorMap[n.status] ?? const Color(0xFF0B1953);
    return GestureDetector(
      onTap: () { if (!n.isRead) { NotificationService().markNotificationRead(uid: uid, notificationId: n.id); } },
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: n.isRead ? const Color(0xFFF8FAFC) : color.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: n.isRead ? const Color(0xFFE2E8F0) : color.withValues(alpha: 0.3)),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          CircleAvatar(radius: 18, backgroundColor: color.withValues(alpha: 0.15), child: Icon(Icons.notifications, color: color, size: 18)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(n.title, style: TextStyle(fontWeight: n.isRead ? FontWeight.w500 : FontWeight.bold, fontSize: 14))),
              if (!n.isRead) Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
            ]),
            const SizedBox(height: 3),
            Text(n.message, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
          ])),
        ]),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════
  // BUILD
  // ═══════════════════════════════════════════════════════════
  @override
  Widget build(BuildContext context) {
    User? authUser;
    try { if (Firebase.apps.isNotEmpty) authUser = FirebaseAuth.instance.currentUser; } catch (_) {}

    return FutureBuilder<Map<String, String>>(
      future: SessionPersistenceService.instance.getUserProfileFields(authUser?.uid ?? ''),
      builder: (context, localFieldsSnap) {
        final localFields = localFieldsSnap.data ?? {};
        final uid = authUser?.uid ?? (localFields['uid']?.isNotEmpty == true ? localFields['uid']! : 'guest');

        return Scaffold(
          backgroundColor: const Color(0xFFFAFAFA),
          appBar: AppBar(
            backgroundColor: Colors.white,
            elevation: 0,
            titleSpacing: 16,
            title: _isEditing
                ? const Text('Edit Profile', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)))
                : const LocalProLogo(size: 32, fontSize: 22),
            actions: [
              if (!_isEditing)
                StreamBuilder<int>(
                  stream: NotificationService().getUnreadCountStream(uid),
                  builder: (context, snap) {
                    final count = snap.data ?? 0;
                    return Stack(children: [
                      IconButton(icon: const Icon(Icons.notifications_outlined, color: Color(0xFF0F172A)), onPressed: () => _showNotificationsPanel(context, uid)),
                      if (count > 0)
                        Positioned(right: 8, top: 8, child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: const BoxDecoration(color: Color(0xFFDC2626), shape: BoxShape.circle),
                          child: Text('$count', style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold)),
                        )),
                    ]);
                  },
                ),
              if (_isEditing) ...[
                TextButton(onPressed: _cancelEdit, child: const Text('Cancel', style: TextStyle(color: Color(0xFF64748B)))),
                TextButton(
                  onPressed: _isSaving ? null : () => _saveProfile(uid),
                  child: _isSaving
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF0B1953)))
                      : const Text('Save', style: TextStyle(color: Color(0xFF0B1953), fontWeight: FontWeight.bold)),
                ),
              ] else
                IconButton(icon: const Icon(Icons.settings_outlined, color: Color(0xFF0F172A)), onPressed: () {}),
            ],
          ),
          body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>?>(
            stream: FirebaseMetricsService().getUserProfileStream(uid),
            builder: (context, snapshot) {
              final d = snapshot.data?.data();

              // ── Real-time values merged with local persistent fallbacks ──
              final nameFs = d?['name'] as String? ?? d?['displayName'] as String?;
              final displayName = (nameFs != null && nameFs.trim().isNotEmpty)
                  ? nameFs.trim()
                  : (_localName.isNotEmpty ? _localName : (localFields['name']?.isNotEmpty == true ? localFields['name']! : (authUser?.displayName ?? 'LocalPro User')));

              final ageFs = d?['age'] as String?;
              final age = (ageFs != null && ageFs.trim().isNotEmpty)
                  ? ageFs.trim()
                  : (_localAge.isNotEmpty ? _localAge : (localFields['age'] ?? ''));

              final dobFs = d?['dob'] as String?;
              final dob = (dobFs != null && dobFs.trim().isNotEmpty)
                  ? dobFs.trim()
                  : (_localDob.isNotEmpty ? _localDob : (localFields['dob'] ?? ''));

              final emailFs = d?['email'] as String?;
              final email = (emailFs != null && emailFs.trim().isNotEmpty)
                  ? emailFs.trim()
                  : (_localEmail.isNotEmpty ? _localEmail : (localFields['email']?.isNotEmpty == true ? localFields['email']! : (authUser?.email ?? '')));

              final phoneFs = d?['phone'] as String?;
              final phone = (phoneFs != null && phoneFs.trim().isNotEmpty)
                  ? phoneFs.trim()
                  : (_localPhone.isNotEmpty ? _localPhone : (localFields['phone'] ?? ''));

              final locationFs = d?['location'] as String?;
              final location = (locationFs != null && locationFs.trim().isNotEmpty)
                  ? locationFs.trim()
                  : (_localLocation.isNotEmpty ? _localLocation : (localFields['location'] ?? ''));

              final role = (d?['role'] as String? ?? 'customer').toUpperCase();
              final loginCount = d?['loginCount'] is int ? d!['loginCount'] as int : 0;

              return SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [

                  // ── Profile Card ──────────────────────────────────
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFFF1F5F9)),
                      boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 14, offset: const Offset(0, 4))],
                    ),
                    child: Column(children: [
                      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        ProfessionalAvatar(
                          photoUrl: d?['profilePhotoUrl'] ?? d?['photoUrl'] ?? d?['avatarUrl'] ?? '',
                          name: displayName,
                          radius: 36,
                        ),
                        const SizedBox(width: 14),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          // Name
                          if (_isEditing)
                            TextFormField(
                              controller: _nameCtrl,
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                              decoration: InputDecoration(hintText: 'Full Name', isDense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10), border: OutlineInputBorder(borderRadius: BorderRadius.circular(10))),
                            )
                          else
                            Row(children: [
                              Expanded(child: Text(
                                displayName.isEmpty ? 'Tap Edit to set your name' : displayName,
                                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: displayName.isEmpty ? const Color(0xFF94A3B8) : const Color(0xFF0F172A)),
                                maxLines: 1, overflow: TextOverflow.ellipsis,
                              )),
                              const Icon(Icons.verified, color: Color(0xFF2563EB), size: 18),
                              IconButton(icon: const Icon(Icons.edit_outlined, size: 18, color: Color(0xFF0B1953)), tooltip: 'Edit Profile', onPressed: () => _enterEditMode(name: displayName, age: age, dob: dob, phone: phone, location: location)),
                            ]),
                          const SizedBox(height: 4),

                          // Email
                          if (email.isNotEmpty)
                            Text(email, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)), overflow: TextOverflow.ellipsis),
                          const SizedBox(height: 6),

                          // Age & DOB Badges
                          if (_isEditing) ...[
                            Row(
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    controller: _ageCtrl,
                                    keyboardType: TextInputType.number,
                                    style: const TextStyle(fontSize: 12),
                                    decoration: InputDecoration(hintText: 'Age', prefixIcon: const Icon(Icons.cake_outlined, size: 16), isDense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8), border: OutlineInputBorder(borderRadius: BorderRadius.circular(8))),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  flex: 2,
                                  child: TextFormField(
                                    controller: _dobCtrl,
                                    style: const TextStyle(fontSize: 12),
                                    decoration: InputDecoration(hintText: 'DOB (YYYY-MM-DD)', prefixIcon: const Icon(Icons.calendar_today_outlined, size: 16), isDense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8), border: OutlineInputBorder(borderRadius: BorderRadius.circular(8))),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                          ] else if (age.isNotEmpty || dob.isNotEmpty) ...[
                            Row(
                              children: [
                                if (age.isNotEmpty)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(color: const Color(0xFFEFF6FF), borderRadius: BorderRadius.circular(6)),
                                    child: Text('Age: $age yrs', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF1D4ED8))),
                                  ),
                                if (age.isNotEmpty && dob.isNotEmpty) const SizedBox(width: 6),
                                if (dob.isNotEmpty)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(color: const Color(0xFFF5F3FF), borderRadius: BorderRadius.circular(6)),
                                    child: Text('DOB: $dob', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF6D28D9))),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 6),
                          ],

                          // Phone
                          if (_isEditing)
                            TextFormField(
                              controller: _phoneCtrl,
                              keyboardType: TextInputType.phone,
                              style: const TextStyle(fontSize: 13),
                              decoration: InputDecoration(hintText: 'Phone Number', prefixIcon: const Icon(Icons.phone_outlined, size: 18), isDense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10), border: OutlineInputBorder(borderRadius: BorderRadius.circular(10))),
                            )
                          else
                            InkWell(
                              onTap: () => _enterEditMode(name: displayName, age: age, dob: dob, phone: phone, location: location),
                              borderRadius: BorderRadius.circular(6),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 2),
                                child: Row(children: [
                                  const Icon(Icons.phone_outlined, size: 13, color: Color(0xFF64748B)),
                                  const SizedBox(width: 4),
                                  Text(
                                    phone.isNotEmpty ? phone : 'Tap to set phone number',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: phone.isNotEmpty ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
                                      fontStyle: phone.isEmpty ? FontStyle.italic : FontStyle.normal,
                                    ),
                                  ),
                                ]),
                              ),
                            ),
                          const SizedBox(height: 6),

                          // Location
                          if (_isEditing)
                            Padding(padding: const EdgeInsets.only(top: 6),
                              child: TextFormField(
                                controller: _locationCtrl,
                                style: const TextStyle(fontSize: 13),
                                decoration: InputDecoration(hintText: 'City / Location', prefixIcon: const Icon(Icons.location_on_outlined, size: 18), isDense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10), border: OutlineInputBorder(borderRadius: BorderRadius.circular(10))),
                              ),
                            )
                          else
                            InkWell(
                              onTap: () => _enterEditMode(name: displayName, age: age, dob: dob, phone: phone, location: location),
                              borderRadius: BorderRadius.circular(10),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(color: const Color(0xFFE0E7FF), borderRadius: BorderRadius.circular(10)),
                                child: Text(
                                  location.isNotEmpty ? '📍 $location • $role' : '📍 Tap to set location • $role',
                                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: location.isNotEmpty ? const Color(0xFF4338CA) : const Color(0xFF6366F1)),
                                ),
                              ),
                            ),
                        ])),
                      ]),
                      const SizedBox(height: 18),

                      // Stat badges (3 stats for customer: Logins, Saved Pros, Reviews)
                      Row(children: [
                        Expanded(child: _buildStat('Logins', '$loginCount')),
                        const SizedBox(width: 8),
                        Expanded(child: _buildStat('Saved Pros', '0')),
                        const SizedBox(width: 8),
                        Expanded(child: _buildStat('Reviews', '0')),
                      ]),
                    ]),
                  ),
                  const SizedBox(height: 22),

                  // ── Account Settings ──────────────────────────────
                  const Text('Account Settings', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                  const SizedBox(height: 10),
                  Container(
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFF1F5F9))),
                    child: Column(children: [
                      _tile(icon: Icons.edit_outlined, title: 'Edit Profile Information', subtitle: 'Update name, age, dob, phone & location', onTap: () => _enterEditMode(name: displayName, age: age, dob: dob, phone: phone, location: location)),
                      const Divider(height: 1, color: Color(0xFFF1F5F9)),
                      _tile(icon: Icons.location_on_outlined, title: 'Saved Addresses', subtitle: 'Manage home, office & delivery locations', onTap: () => _showAddressesSheet(context, uid)),
                      const Divider(height: 1, color: Color(0xFFF1F5F9)),
                      _tile(icon: Icons.notifications_none_outlined, title: 'Notification Preferences', subtitle: 'Booking updates & promotional alerts', onTap: () => _showNotificationsPrefs(context, uid)),
                    ]),
                  ),
                  const SizedBox(height: 22),

                  // ── Account Actions ───────────────────────────────
                  const Text('Account', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                  const SizedBox(height: 10),
                  Container(
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFF1F5F9))),
                    child: _tile(
                      icon: Icons.logout_rounded,
                      title: 'Log Out',
                      subtitle: 'Safely sign out of your account',
                      titleColor: const Color(0xFFDC2626),
                      iconColor: const Color(0xFFDC2626),
                      onTap: () async {
                        try { if (Firebase.apps.isNotEmpty) await FirebaseAuth.instance.signOut(); } catch (_) {}
                        if (widget.onLogout != null) widget.onLogout!();
                      },
                    ),
                  ),
                  const SizedBox(height: 32),
                ]),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildStat(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
      decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFF1F5F9))),
      child: Column(children: [
        Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF64748B), fontWeight: FontWeight.w500)),
      ]),
    );
  }

  Widget _tile({required IconData icon, required String title, required String subtitle, Color titleColor = const Color(0xFF0F172A), Color iconColor = const Color(0xFF0B1953), VoidCallback? onTap}) {
    return Material(
      color: Colors.transparent,
      child: ListTile(
        onTap: onTap,
        leading: Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: iconColor.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(10)), child: Icon(icon, color: iconColor, size: 20)),
        title: Text(title, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: titleColor)),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
        trailing: const Icon(Icons.chevron_right, color: Color(0xFF94A3B8), size: 20),
      ),
    );
  }
}
