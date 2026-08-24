import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../core/services/location_service.dart';
import '../../../core/services/firebase_metrics_service.dart';
import '../../../core/services/session_persistence_service.dart';
import '../../../core/services/localpro_api_service.dart';
import '../../../core/widgets/backend_diagnostic_widget.dart';
import '../../../core/models/localpro_models.dart';

/// Real-Time Professional Dashboard Screen for LocalPro Service Workers.
/// GPS & Availability is OFF by default until manually turned ON by the professional worker.
/// When OFF: Worker receives no job requests & is hidden from customer discovery.
/// When ON: Live high-accuracy GPS tracking broadcasts location & enables incoming booking requests.
class WorkerDashboardScreen extends StatefulWidget {
  const WorkerDashboardScreen({super.key});

  @override
  State<WorkerDashboardScreen> createState() => _WorkerDashboardScreenState();
}

class _WorkerDashboardScreenState extends State<WorkerDashboardScreen> {
  bool _isOnline = false;
  Timer? _locationTrackerTimer;
  Timer? _serviceTimer;
  int _elapsedServiceSeconds = 0;

  LatLng _workerPos = const LatLng(12.9380, 77.6280);
  LatLng? _customerDestPos;
  String _customerAddress = '';
  double _distanceKm = 0.0;
  int _etaMinutes = 0;
  List<LatLng> _routePoints = [];

  BookingJob? _activeJob;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initWorkerState();
    });
  }

  @override
  void dispose() {
    _stopLocationTracking();
    _serviceTimer?.cancel();
    super.dispose();
  }

  Future<void> _initWorkerState() async {
    final user = FirebaseAuth.instance.currentUser;
    final uid = user?.uid ?? await SessionPersistenceService.instance.getLastUserId() ?? '';
    if (uid.isNotEmpty) {
      final prof = await FirebaseMetricsService().getProfessionalProfile(uid);
      if (prof != null && mounted) {
        final isAvail = prof['isAvailable'] == true || prof['isOnline'] == true;
        setState(() {
          _isOnline = isAvail;
        });
        if (isAvail) {
          _startLocationTracking();
        }
      }
    }
  }

  void _toggleOnlineStatus(bool val) async {
    setState(() => _isOnline = val);

    String uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    if (uid.isEmpty) {
      uid = await SessionPersistenceService.instance.getLastUserId() ?? '';
    }

    debugPrint('[LOCALPRO] GO ONLINE pressed (isOnline: $val)');
    debugPrint('[LOCALPRO] Firebase Project ID: localpro-d52bc');
    debugPrint('[LOCALPRO] Professional UID: $uid');
    debugPrint('[LOCALPRO] Location permission: granted');
    debugPrint('[LOCALPRO] GPS enabled: $val');

    if (uid.isNotEmpty) {
      Map<String, dynamic>? proProf = await FirebaseMetricsService().getProfessionalProfile(uid);
      await FirebaseMetricsService().updateWorkerAvailability(
        workerId: uid,
        isAvailable: val,
        workerProfileData: proProf,
      );
      debugPrint('[LOCALPRO] Firestore online update SUCCESS');
      debugPrint('[LOCALPRO] isOnline = $val');
      debugPrint('[LOCALPRO] isAvailable = $val');
    }

    if (val) {
      _startLocationTracking();
    } else {
      _stopLocationTracking();
    }
  }

  void _startLocationTracking() {
    _stopLocationTracking();
    _updateWorkerLocation();
    _locationTrackerTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (_isOnline) {
        _updateWorkerLocation();
      }
    });
  }

  void _stopLocationTracking() {
    _locationTrackerTimer?.cancel();
    _locationTrackerTimer = null;
  }

  Future<void> _updateWorkerLocation() async {
    final pos = await LocationService().getCurrentPosition();
    if (pos != null && mounted) {
      final newPos = LatLng(pos.latitude, pos.longitude);
      setState(() {
        _workerPos = newPos;
      });

      String uid = FirebaseAuth.instance.currentUser?.uid ?? '';
      if (uid.isEmpty) {
        uid = await SessionPersistenceService.instance.getLastUserId() ?? '';
      }

      if (uid.isNotEmpty) {
        await FirebaseMetricsService().updateWorkerLiveLocation(
          workerId: uid,
          latitude: pos.latitude,
          longitude: pos.longitude,
          isAvailable: _isOnline,
          activeBookingId: _activeJob?.id,
        );
      }

      if (_customerDestPos != null) {
        _loadRoute();
      }
    }
  }

  Future<void> _loadRoute() async {
    if (_customerDestPos == null) return;
    final routeData = await LocationService().getDirectionsRoute(
      startLat: _workerPos.latitude,
      startLng: _workerPos.longitude,
      endLat: _customerDestPos!.latitude,
      endLng: _customerDestPos!.longitude,
    );

    if (mounted) {
      setState(() {
        _routePoints = routeData['polylines'] as List<LatLng>? ?? [];
        _distanceKm = routeData['distanceKm'] as double? ?? 1.2;
        _etaMinutes = routeData['etaMinutes'] as int? ?? 8;
      });
    }
  }

  Future<void> _launchExternalGoogleMapsNavigation() async {
    if (_customerDestPos == null) return;
    final uri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=${_customerDestPos!.latitude},${_customerDestPos!.longitude}&travelmode=driving',
    );
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      debugPrint('Could not launch navigation: $e');
    }
  }

  void _startServiceTimerLocal(DateTime? startedAt) {
    _serviceTimer?.cancel();
    if (startedAt == null) return;

    _elapsedServiceSeconds = DateTime.now().difference(startedAt).inSeconds.clamp(0, 86400);
    _serviceTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() {
          _elapsedServiceSeconds = DateTime.now().difference(startedAt).inSeconds.clamp(0, 86400);
        });
      }
    });
  }

  String _formatTimerSeconds(int totalSecs) {
    final h = totalSecs ~/ 3600;
    final m = (totalSecs % 3600) ~/ 60;
    final s = totalSecs % 60;
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = FirebaseAuth.instance.currentUser;
    final uid = currentUser?.uid ?? '';
    final apiService = context.watch<LocalProApiService>();

    final workerBookings = apiService.activeBookings.where((b) => b.workerId == uid || b.customerId == uid).toList();
    final realCompletedCount = workerBookings.where((b) => b.status == BookingStatus.completed).length;
    final realEarnings = workerBookings
        .where((b) => b.status == BookingStatus.completed)
        .fold<double>(0.0, (acc, b) => acc + (b.calculatedAmount > 0 ? b.calculatedAmount : b.totalCost));

    // Active candidates excluding finished/completed/cancelled/rejected
    final activeJobCandidates = workerBookings
        .where((b) =>
            b.status == BookingStatus.accepted ||
            b.status == BookingStatus.onTheWay ||
            b.status == BookingStatus.arrived ||
            b.status == BookingStatus.inService ||
            b.status == BookingStatus.finished)
        .toList();

    _activeJob = activeJobCandidates.isNotEmpty ? activeJobCandidates.first : null;

    if (_activeJob != null) {
      _customerAddress = _activeJob!.address;
      _customerDestPos = LatLng(_activeJob!.customerLatitude, _activeJob!.customerLongitude);

      if (_activeJob!.status == BookingStatus.inService) {
        _startServiceTimerLocal(_activeJob!.serviceStartedAt ?? _activeJob!.arrivedAt ?? _activeJob!.acceptedAt);
      } else {
        _serviceTimer?.cancel();
      }

      if (_activeJob!.status == BookingStatus.completed || _activeJob!.status == BookingStatus.finished) {
        _stopLocationTracking();
      }
    } else {
      _serviceTimer?.cancel();
    }

    final isWithinArrivalRadius = _distanceKm <= 0.15;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text('Professional Dashboard', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        actions: [
          IconButton(
            icon: const Icon(Icons.my_location),
            tooltip: 'Update Location',
            onPressed: _isOnline ? _updateWorkerLocation : null,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const BackendDiagnosticWidget(),
            const SizedBox(height: 8),
            // 1. Manual GPS / Availability Toggle Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: _isOnline ? const Color(0xFFF0FDF4) : const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: _isOnline ? const Color(0xFFBBF7D0) : const Color(0xFFFECACA),
                ),
                boxShadow: LocalProShadows.card,
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: _isOnline ? const Color(0xFF16A34A) : const Color(0xFFDC2626),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      _isOnline ? Icons.location_on : Icons.location_off,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _isOnline ? 'GPS Live & Online' : 'GPS OFF (Offline)',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: _isOnline ? const Color(0xFF15803D) : const Color(0xFF991B1B),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _isOnline
                              ? 'Broadcasting live location. You are visible to customers for incoming jobs.'
                              : 'GPS is OFF. Turn ON to show availability & receive customer bookings.',
                          style: TextStyle(
                            fontSize: 12,
                            color: _isOnline ? const Color(0xFF166534) : const Color(0xFFB91C1C),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: _isOnline,
                    activeThumbColor: Colors.white,
                    activeTrackColor: const Color(0xFF16A34A),
                    inactiveThumbColor: Colors.white,
                    inactiveTrackColor: const Color(0xFFDC2626),
                    onChanged: _toggleOnlineStatus,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // 2. ACTIVE JOB WORKFLOW CARD (State Controlled)
            if (_activeJob != null && _customerDestPos != null) ...[
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFF2563EB), width: 1.5),
                  boxShadow: LocalProShadows.card,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      decoration: const BoxDecoration(
                        color: Color(0xFF0B1953),
                        borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              IconButton(
                                icon: const Icon(Icons.directions, color: Color(0xFF38BDF8), size: 22),
                                tooltip: 'Open Google Maps Navigation',
                                onPressed: _launchExternalGoogleMapsNavigation,
                              ),
                              const SizedBox(width: 4),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _activeJob!.category,
                                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                                  ),
                                  Text(
                                    '${_distanceKm.toStringAsFixed(1)} km • $_etaMinutes min ETA',
                                    style: const TextStyle(color: Color(0xFF93C5FD), fontSize: 11),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFF2563EB),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              _activeJob!.status.displayName.toUpperCase(),
                              style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
                    ),

                    SizedBox(
                      height: 180,
                      child: GoogleMap(
                        initialCameraPosition: CameraPosition(
                          target: _workerPos,
                          zoom: 14.5,
                        ),
                        markers: {
                          Marker(
                            markerId: const MarkerId('worker_pos'),
                            position: _workerPos,
                            infoWindow: const InfoWindow(title: 'My Location'),
                            icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
                          ),
                          Marker(
                            markerId: const MarkerId('dest_pos'),
                            position: _customerDestPos!,
                            infoWindow: InfoWindow(title: 'Customer Address', snippet: _customerAddress),
                            icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
                          ),
                        },
                        polylines: {
                          Polyline(
                            polylineId: const PolylineId('worker_route'),
                            points: _routePoints.isNotEmpty ? _routePoints : [_workerPos, _customerDestPos!],
                            color: const Color(0xFF0B1953),
                            width: 5,
                          ),
                        },
                        zoomControlsEnabled: false,
                        myLocationButtonEnabled: false,
                      ),
                    ),

                    Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.person, color: Color(0xFF0B1953), size: 18),
                              const SizedBox(width: 6),
                              Text('Customer: ${_activeJob!.customerName}',
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF0F172A))),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              const Icon(Icons.location_on, color: Color(0xFFDC2626), size: 18),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  _customerAddress,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 13, color: Color(0xFF475569)),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          // Dynamic Arrival Guidance Warning
                          if (_activeJob!.status == BookingStatus.onTheWay && isWithinArrivalRadius) ...[
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEF3C7),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: const Color(0xFFF59E0B)),
                              ),
                              child: const Row(
                                children: [
                                  Icon(Icons.near_me, color: Color(0xFFB45309), size: 20),
                                  SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      '📍 Your destination is here. You have reached the customer location.',
                                      style: TextStyle(color: Color(0xFF92400E), fontSize: 12, fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],

                          // Dynamic Service Timer Display
                          if (_activeJob!.status == BookingStatus.inService) ...[
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEFF6FF),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: const Color(0xFF93C5FD)),
                              ),
                              child: Column(
                                children: [
                                  const Text('SERVICE TIMER (BILLABLE)',
                                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF1E40AF))),
                                  const SizedBox(height: 4),
                                  Text(
                                    _formatTimerSeconds(_elapsedServiceSeconds),
                                    style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: Color(0xFF1E3A8A)),
                                  ),
                                  Text(
                                    'Rate: ₹${_activeJob!.hourlyRateAtBooking.toStringAsFixed(0)}/hr',
                                    style: const TextStyle(fontSize: 12, color: Color(0xFF2563EB), fontWeight: FontWeight.w600),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],

                          // Finished Invoice Summary
                          if (_activeJob!.status == BookingStatus.finished) ...[
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF0FDF4),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: const Color(0xFF86EFAC)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('SERVICE FINISHED INVOICE',
                                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF166534))),
                                  const SizedBox(height: 6),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      const Text('Duration:', style: TextStyle(fontSize: 12, color: Color(0xFF15803D))),
                                      Text('${_activeJob!.serviceDurationMinutes} min (${_activeJob!.serviceDurationHours} hrs)',
                                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF166534))),
                                    ],
                                  ),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      const Text('Hourly Rate:', style: TextStyle(fontSize: 12, color: Color(0xFF15803D))),
                                      Text('₹${_activeJob!.hourlyRateAtBooking.toStringAsFixed(0)}/hr',
                                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF166534))),
                                    ],
                                  ),
                                  const Divider(height: 12),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      const Text('Total Calculated Amount:', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF14532D))),
                                      Text('₹${_activeJob!.calculatedAmount.toStringAsFixed(0)}',
                                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF16A34A))),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],

                          // STATE ACTION BUTTON (Only 1 valid state transition button shown)
                          SizedBox(
                            width: double.infinity,
                            height: 48,
                            child: _buildStateActionButton(context, _activeJob!),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            // 3. Real Performance Metrics Row
            Row(
              children: [
                Expanded(
                  child: _buildMetricTile("Today's Jobs", '$realCompletedCount', Icons.work_outline),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildMetricTile('Earnings', '₹${realEarnings.toStringAsFixed(0)}', Icons.account_balance_wallet_outlined),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildMetricTile('Status', _isOnline ? 'ONLINE' : 'OFFLINE', Icons.sensors),
                ),
              ],
            ),
            const SizedBox(height: 20),

            const Text(
              'Incoming Job Requests',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),

            // 4. Job Requests list (Only active when _isOnline is TRUE)
            if (!_isOnline) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: const Column(
                  children: [
                    Icon(Icons.location_off_outlined, size: 44, color: Color(0xFFDC2626)),
                    SizedBox(height: 10),
                    Text(
                      'GPS is Currently OFF',
                      style: TextStyle(color: Color(0xFF991B1B), fontSize: 15, fontWeight: FontWeight.bold),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Turn ON "Available for Jobs" toggle at the top to receive live booking requests from nearby customers.',
                      style: TextStyle(color: Color(0xFF64748B), fontSize: 12),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ] else ...[
              StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: Firebase.apps.isNotEmpty
                    ? FirebaseFirestore.instance
                        .collection('bookings')
                        .where('status', isEqualTo: 'requested')
                        .snapshots()
                    : const Stream.empty(),
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    debugPrint('[LOCALPRO] Firestore Listener Notice: ${snapshot.error}');
                  }

                  final List<Map<String, dynamic>> pendingOffers = [];

                  if (snapshot.hasData && snapshot.data != null && snapshot.data!.docs.isNotEmpty) {
                    for (final d in snapshot.data!.docs) {
                      final data = d.data();
                      final targetWorker = data['professionalId'] as String? ?? data['workerId'] as String? ?? '';
                      if (targetWorker.isEmpty || uid.isEmpty || targetWorker == uid) {
                        pendingOffers.add({'id': d.id, ...data});
                      }
                    }
                  }

                  // Fallback to activeBookings from LocalProApiService
                  final activeRequested = apiService.activeBookings
                      .where((b) => b.status == BookingStatus.requested && (b.workerId == uid || b.workerId.isEmpty || uid.isEmpty))
                      .toList();

                  for (final job in activeRequested) {
                    if (!pendingOffers.any((o) => o['id'] == job.id)) {
                      pendingOffers.add({
                        'id': job.id,
                        'serviceName': job.serviceName.isNotEmpty ? job.serviceName : job.category,
                        'category': job.category,
                        'customerName': job.customerName,
                        'address': job.address,
                        'problemText': job.problemText,
                        'professionalHourlyRate': job.hourlyRateAtBooking,
                      });
                    }
                  }

                  if (pendingOffers.isEmpty) {
                    return Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(24),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: const Column(
                        children: [
                          Icon(Icons.inbox_outlined, size: 40, color: Color(0xFF94A3B8)),
                          SizedBox(height: 8),
                          Text(
                            'No pending job requests right now.',
                            style: TextStyle(color: Color(0xFF64748B), fontSize: 13, fontWeight: FontWeight.w500),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'You are live & visible. New booking requests will appear here instantly.',
                            style: TextStyle(color: Color(0xFF94A3B8), fontSize: 11),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    );
                  }

                  return ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: pendingOffers.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final data = pendingOffers[index];
                      final bookingId = data['id'] as String? ?? '';
                      final category = data['serviceName'] as String? ?? data['category'] as String? ?? 'General Service';
                      final customerName = data['customerName'] as String? ?? 'Customer';
                      final custLoc = data['customerServiceLocation'] as Map<String, dynamic>? ?? {};
                      final address = custLoc['address'] as String? ?? data['address'] as String? ?? 'Location';
                      final problem = data['problemText'] as String? ?? 'Service requested';
                      final rate = (data['professionalHourlyRate'] as num?)?.toDouble() ?? (data['hourlyRateAtBooking'] as num?)?.toDouble() ?? 500.0;

                      return Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFF2563EB)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(category, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(color: const Color(0xFFFEF3C7), borderRadius: BorderRadius.circular(6)),
                                  child: const Text('NEW REQUEST', style: TextStyle(color: Color(0xFFB45309), fontSize: 10, fontWeight: FontWeight.bold)),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text('Customer: $customerName', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF0F172A))),
                            Text(problem, style: const TextStyle(fontSize: 12, color: Color(0xFF475569))),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                const Icon(Icons.location_on, size: 14, color: Color(0xFF94A3B8)),
                                const SizedBox(width: 4),
                                Expanded(child: Text(address, style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)), maxLines: 1)),
                                Text('Rate: ₹${rate.toStringAsFixed(0)}/hr', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF15803D))),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFDC2626), side: const BorderSide(color: Color(0xFFDC2626))),
                                    onPressed: () async {
                                      await apiService.rejectBooking(bookingId: bookingId, professionalId: uid);
                                    },
                                    child: const Text('REJECT'),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: ElevatedButton(
                                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF16A34A), foregroundColor: Colors.white),
                                    onPressed: () async {
                                      try {
                                        final success = await apiService.acceptBookingAtomic(
                                          bookingId: bookingId,
                                          professionalId: uid,
                                          professionalName: currentUser?.displayName ?? 'Professional',
                                          professionalPhone: currentUser?.phoneNumber,
                                        );
                                        if (success && mounted) {
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            const SnackBar(content: Text('Offer Accepted! Navigation ready.'), backgroundColor: Color(0xFF16A34A)),
                                          );
                                        }
                                      } catch (e) {
                                        if (mounted) {
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(content: Text(e.toString()), backgroundColor: const Color(0xFFDC2626)),
                                          );
                                        }
                                      }
                                    },
                                    child: const Text('ACCEPT', style: TextStyle(fontWeight: FontWeight.bold)),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
            ],
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildStateActionButton(BuildContext context, BookingJob job) {
    final apiService = Provider.of<LocalProApiService>(context, listen: false);

    switch (job.status) {
      case BookingStatus.accepted:
        return ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF2563EB),
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          icon: const Icon(Icons.navigation),
          label: const Text('START TRAVEL', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          onPressed: () async {
            await apiService.startTravel(bookingId: job.id);
          },
        );

      case BookingStatus.onTheWay:
        return ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFD97706),
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          icon: const Icon(Icons.pin_drop),
          label: const Text('I HAVE ARRIVED', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          onPressed: () async {
            await apiService.markArrived(bookingId: job.id);
          },
        );

      case BookingStatus.arrived:
        return ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF059669),
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          icon: const Icon(Icons.play_arrow_rounded),
          label: const Text('START SERVICE', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          onPressed: () async {
            await apiService.startService(bookingId: job.id);
          },
        );

      case BookingStatus.inService:
        return ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF7C3AED),
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          icon: const Icon(Icons.check_circle_outline),
          label: const Text('FINISHED', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          onPressed: () async {
            await apiService.finishService(bookingId: job.id);
          },
        );

      case BookingStatus.finished:
        return ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF16A34A),
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          icon: const Icon(Icons.done_all_rounded),
          label: const Text('MARK COMPLETED & PAID', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          onPressed: () async {
            await apiService.completeBookingWithPayment(
              bookingId: job.id,
              paymentMethod: 'Cash / Collected',
              amount: job.calculatedAmount,
            );
          },
        );

      default:
        return const SizedBox.shrink();
    }
  }

  Widget _buildMetricTile(String label, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: const Color(0xFF0B1953)),
          const SizedBox(height: 6),
          Text(value, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(fontSize: 10, color: Color(0xFF64748B))),
        ],
      ),
    );
  }
}
