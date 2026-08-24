import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../core/models/localpro_models.dart';
import '../../../core/widgets/professional_avatar.dart';
import 'package:provider/provider.dart';
import '../../../core/services/location_service.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/services/localpro_api_service.dart';
import '../widgets/rating_review_dialog.dart';
import 'messages_screen.dart';

/// Real-Time Live Google Maps Booking Tracking Screen for LocalPro Customers.
/// Listens to live booking document updates from Firebase Firestore, renders moving worker markers,
/// route polylines, real-time ETA, service timer, dynamic invoice breakdown with payment method options (QR/Cash),
/// and rating & review submission for professionals.
class TrackBookingScreen extends StatefulWidget {
  final BookingJob job;

  const TrackBookingScreen({super.key, required this.job});

  @override
  State<TrackBookingScreen> createState() => _TrackBookingScreenState();
}

class _TrackBookingScreenState extends State<TrackBookingScreen> {
  final Completer<GoogleMapController> _mapControllerCompleter = Completer();
  late LatLng _customerLocation;
  late LatLng _workerLocation;
  double _distanceKm = 1.5;
  int _etaMinutes = 12;
  List<LatLng> _polylinePoints = [];

  Timer? _customerServiceTimer;
  int _elapsedServiceSeconds = 0;
  String _selectedPaymentMethod = 'QR Code';
  bool _isProcessingPayment = false;

  @override
  void initState() {
    super.initState();
    _customerLocation = LatLng(widget.job.customerLatitude, widget.job.customerLongitude);
    _workerLocation = LatLng(widget.job.workerLatitude, widget.job.workerLongitude);
    _loadInitialRoute();
  }

  @override
  void dispose() {
    _customerServiceTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadInitialRoute() async {
    final routeData = await LocationService().getDirectionsRoute(
      startLat: _workerLocation.latitude,
      startLng: _workerLocation.longitude,
      endLat: _customerLocation.latitude,
      endLng: _customerLocation.longitude,
    );

    if (mounted) {
      setState(() {
        _polylinePoints = routeData['polylines'] as List<LatLng>? ?? [];
        _distanceKm = routeData['distanceKm'] as double? ?? widget.job.distanceKm;
        _etaMinutes = routeData['etaMinutes'] as int? ?? widget.job.etaMinutes;
      });
      _fitMapToMarkers();
    }
  }

  Future<void> _onWorkerLocationUpdate(double newLat, double newLng) async {
    final newWorkerPos = LatLng(newLat, newLng);
    if ((newWorkerPos.latitude - _workerLocation.latitude).abs() < 0.0001 &&
        (newWorkerPos.longitude - _workerLocation.longitude).abs() < 0.0001) {
      return;
    }

    _workerLocation = newWorkerPos;
    final dist = LocationService().calculateHaversineDistance(
      newLat,
      newLng,
      _customerLocation.latitude,
      _customerLocation.longitude,
    );
    final eta = LocationService().calculateETA(dist);

    if (mounted) {
      setState(() {
        _distanceKm = dist;
        _etaMinutes = eta;
      });
      _updatePolyline();
    }
  }

  Future<void> _updatePolyline() async {
    final routeData = await LocationService().getDirectionsRoute(
      startLat: _workerLocation.latitude,
      startLng: _workerLocation.longitude,
      endLat: _customerLocation.latitude,
      endLng: _customerLocation.longitude,
    );
    if (mounted) {
      setState(() {
        _polylinePoints = routeData['polylines'] as List<LatLng>? ?? [];
      });
    }
  }

  Future<void> _fitMapToMarkers() async {
    if (!_mapControllerCompleter.isCompleted) return;
    final controller = await _mapControllerCompleter.future;

    final southWestLat = _workerLocation.latitude < _customerLocation.latitude ? _workerLocation.latitude : _customerLocation.latitude;
    final southWestLng = _workerLocation.longitude < _customerLocation.longitude ? _workerLocation.longitude : _customerLocation.longitude;
    final northEastLat = _workerLocation.latitude > _customerLocation.latitude ? _workerLocation.latitude : _customerLocation.latitude;
    final northEastLng = _workerLocation.longitude > _customerLocation.longitude ? _workerLocation.longitude : _customerLocation.longitude;

    controller.animateCamera(
      CameraUpdate.newLatLngBounds(
        LatLngBounds(
          southwest: LatLng(southWestLat - 0.003, southWestLng - 0.003),
          northeast: LatLng(northEastLat + 0.003, northEastLng + 0.003),
        ),
        50,
      ),
    );
  }

  void _startTimerFromTimestamp(DateTime? startTs) {
    _customerServiceTimer?.cancel();
    if (startTs == null) return;

    _elapsedServiceSeconds = DateTime.now().difference(startTs).inSeconds.clamp(0, 86400);
    _customerServiceTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() {
          _elapsedServiceSeconds = DateTime.now().difference(startTs).inSeconds.clamp(0, 86400);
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

  void _showCancelBookingDialog(BuildContext context) {
    String selectedReason = 'Worker taking too long to arrive';
    final List<String> cancellationReasons = [
      'Worker taking too long to arrive',
      'Change of plans / Service no longer needed',
      'Booked by mistake',
      'Price is higher than expected',
      'Found alternative service provider',
      'Emergency / Personal reason',
    ];

    showDialog(
      context: context,
      builder: (dCtx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Row(
            children: [
              Icon(Icons.cancel_outlined, color: Color(0xFFDC2626)),
              SizedBox(width: 8),
              Text('Cancel Booking', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Please select a reason for cancelling this booking:',
                  style: TextStyle(fontSize: 13, color: Color(0xFF475569)),
                ),
                const SizedBox(height: 12),
                ...cancellationReasons.map((reason) => RadioListTile<String>(
                      title: Text(reason, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
                      value: reason,
                      groupValue: selectedReason,
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      activeColor: const Color(0xFFDC2626),
                      onChanged: (val) {
                        if (val != null) setDialogState(() => selectedReason = val);
                      },
                    )),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dCtx),
              child: const Text('Keep Booking', style: TextStyle(color: Color(0xFF64748B))),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFDC2626),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () async {
                final uid = FirebaseAuth.instance.currentUser?.uid ?? 'customer';
                await NotificationService().cancelBooking(bookingId: widget.job.id, customerUid: uid);
                if (context.mounted) {
                  try {
                    Provider.of<LocalProApiService>(context, listen: false).cancelBooking(widget.job.id);
                  } catch (_) {}
                }
                if (mounted) {
                  Navigator.pop(dCtx);
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Booking #${widget.job.id} cancelled. Reason: $selectedReason'),
                      backgroundColor: const Color(0xFFDC2626),
                    ),
                  );
                }
              },
              child: const Text('Confirm Cancel', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _makePhoneCall(BuildContext context, String workerUid, String workerName) async {
    String phoneNumber = widget.job.workerPhone;
    try {
      if (phoneNumber.isEmpty && Firebase.apps.isNotEmpty && workerUid.isNotEmpty) {
        final doc = await FirebaseFirestore.instance.collection('users').doc(workerUid).get();
        if (doc.exists && doc.data() != null) {
          final data = doc.data()!;
          phoneNumber = data['phone'] as String? ?? data['phoneNumber'] as String? ?? '';
        }
      }
    } catch (_) {}

    if (phoneNumber.trim().isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Phone number not provided by $workerName')),
        );
      }
      return;
    }

    final telUri = Uri.parse('tel:$phoneNumber');
    bool launched = false;
    try {
      launched = await launchUrl(telUri, mode: LaunchMode.externalApplication);
    } catch (e) {
      launched = false;
    }

    if (!launched && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.phone_in_talk, color: Colors.white, size: 20),
              const SizedBox(width: 8),
              Expanded(child: Text('Dialing $workerName: $phoneNumber')),
            ],
          ),
          backgroundColor: const Color(0xFF0B1953),
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  void _openWorkerChat(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const MessagesScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final steps = [
      {'title': 'Request Sent', 'desc': 'Searching for professional response...'},
      {'title': 'Accepted', 'desc': 'Professional accepted job request'},
      {'title': 'On The Way', 'desc': 'Professional traveling to service location'},
      {'title': 'Arrived', 'desc': 'Professional arrived at premises'},
      {'title': 'In Service', 'desc': 'Work in progress • Billable timer running'},
      {'title': 'Finished & Completed', 'desc': 'Service completed & invoice calculated'},
    ];

    final streamRef = Firebase.apps.isNotEmpty
        ? FirebaseFirestore.instance.collection('bookings').doc(widget.job.id).snapshots()
        : const Stream<DocumentSnapshot<Map<String, dynamic>>?>.empty();

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>?>(
      stream: streamRef,
      builder: (context, snapshot) {
        BookingJob job = widget.job;

        if (snapshot.hasData && snapshot.data != null && snapshot.data!.exists) {
          final data = snapshot.data!.data();
          if (data != null) {
            job = BookingJob.fromFirestore(snapshot.data!.id, data);
            _customerLocation = LatLng(job.customerLatitude, job.customerLongitude);

            final profLoc = data['professionalLocation'] as Map<String, dynamic>? ?? {};
            final lat = (profLoc['latitude'] as num?)?.toDouble() ?? job.workerLatitude;
            final lng = (profLoc['longitude'] as num?)?.toDouble() ?? job.workerLongitude;
            _onWorkerLocationUpdate(lat, lng);

            if (job.status == BookingStatus.inService) {
              _startTimerFromTimestamp(job.serviceStartedAt ?? job.arrivedAt ?? job.acceptedAt);
            } else {
              _customerServiceTimer?.cancel();
            }
          }
        }

        final currentStep = job.status.stepIndex;

        return Scaffold(
          backgroundColor: LocalProColors.surface,
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Live Booking Tracker'),
                Text(
                  'Booking ID: ${job.id}',
                  style: const TextStyle(fontSize: 11, color: LocalProColors.onSurfaceVariant),
                ),
              ],
            ),
            actions: [
              if (job.status == BookingStatus.requested || job.status == BookingStatus.accepted)
                IconButton(
                  icon: const Icon(Icons.cancel_outlined, color: Color(0xFFDC2626)),
                  tooltip: 'Cancel Booking',
                  onPressed: () => _showCancelBookingDialog(context),
                ),
            ],
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. DYNAMIC STATUS HEADER BANNER
                _buildDynamicStatusHeader(context, job),
                const SizedBox(height: 16),

                // 2. INTERACTIVE GOOGLE MAP TRACKER
                if (job.status != BookingStatus.rejected && job.status != BookingStatus.cancelled) ...[
                  Container(
                    height: 230,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(LocalProRadii.xl),
                      border: Border.all(color: LocalProColors.outlineVariant),
                      boxShadow: LocalProShadows.card,
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(LocalProRadii.xl),
                      child: Stack(
                        children: [
                          GoogleMap(
                            initialCameraPosition: CameraPosition(
                              target: _workerLocation,
                              zoom: 14.5,
                            ),
                            markers: {
                              Marker(
                                markerId: const MarkerId('customer_dest'),
                                position: _customerLocation,
                                infoWindow: InfoWindow(title: 'Service Destination', snippet: job.address),
                                icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
                              ),
                              Marker(
                                markerId: const MarkerId('worker_live'),
                                position: _workerLocation,
                                infoWindow: InfoWindow(title: job.workerName, snippet: '${job.workerTitle} • $_distanceKm km away'),
                                icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
                              ),
                            },
                            polylines: {
                              Polyline(
                                polylineId: const PolylineId('tracking_route'),
                                points: _polylinePoints.isNotEmpty ? _polylinePoints : [_workerLocation, _customerLocation],
                                color: const Color(0xFF0B1953),
                                width: 5,
                              ),
                            },
                            onMapCreated: (controller) {
                              if (!_mapControllerCompleter.isCompleted) {
                                _mapControllerCompleter.complete(controller);
                              }
                              _fitMapToMarkers();
                            },
                            zoomControlsEnabled: false,
                            myLocationButtonEnabled: false,
                            compassEnabled: true,
                          ),

                          Positioned(
                            top: 12,
                            right: 12,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.85),
                                borderRadius: BorderRadius.circular(20),
                                boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 6)],
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.directions_car, color: Color(0xFF38BDF8), size: 16),
                                  const SizedBox(width: 6),
                                  Text(
                                    'ETA: $_etaMinutes mins (${_distanceKm.toStringAsFixed(1)} km)',
                                    style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                                  ),
                                ],
                              ),
                            ),
                          ),

                          Positioned(
                            bottom: 12,
                            right: 12,
                            child: FloatingActionButton.small(
                              heroTag: 'track_recenter_btn',
                              backgroundColor: Colors.white,
                              foregroundColor: const Color(0xFF0B1953),
                              onPressed: _fitMapToMarkers,
                              child: const Icon(Icons.center_focus_strong),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                ],

                // 3. SERVICE TIMER CARD (When in_service)
                if (job.status == BookingStatus.inService) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFF93C5FD)),
                    ),
                    child: Column(
                      children: [
                        const Text('🔧 WORK IN PROGRESS', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF1E40AF))),
                        const SizedBox(height: 4),
                        Text(
                          _formatTimerSeconds(_elapsedServiceSeconds),
                          style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: Color(0xFF1E3A8A)),
                        ),
                        Text(
                          'Hourly Rate: ₹${job.hourlyRateAtBooking.toStringAsFixed(0)}/hr',
                          style: const TextStyle(fontSize: 13, color: Color(0xFF2563EB), fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                ],

                // 4. DIGITAL INVOICE & PAYMENT METHOD SELECTION CARD
                if (job.status == BookingStatus.finished || job.status == BookingStatus.completed) ...[
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFF16A34A), width: 1.5),
                      boxShadow: LocalProShadows.card,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.receipt_long, color: Color(0xFF16A34A), size: 22),
                            const SizedBox(width: 8),
                            const Text('Service Invoice & Payment', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: job.status == BookingStatus.completed ? const Color(0xFFDCFCE7) : const Color(0xFFFEF3C7),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                job.status == BookingStatus.completed ? 'PAID & FINISHED' : 'PAYMENT DUE',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: job.status == BookingStatus.completed ? const Color(0xFF15803D) : const Color(0xFFB45309),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 20),
                        _buildInvoiceRow('Professional', job.workerName),
                        _buildInvoiceRow('Service Category', job.serviceName),
                        _buildInvoiceRow('Service Duration', '${job.serviceDurationMinutes} mins (${job.serviceDurationHours} hrs)'),
                        _buildInvoiceRow('Hourly Rate', '₹${job.hourlyRateAtBooking.toStringAsFixed(0)}/hr'),
                        const Divider(height: 20),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Total Calculated Amount', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                            Text(
                              '₹${job.calculatedAmount.toStringAsFixed(0)}',
                              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF16A34A)),
                            ),
                          ],
                        ),

                        // PAYMENT METHOD SELECTOR (When status is finished)
                        if (job.status == BookingStatus.finished) ...[
                          const SizedBox(height: 16),
                          const Text(
                            'Select Payment Method:',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF334155)),
                          ),
                          const SizedBox(height: 10),

                          Row(
                            children: [
                              // QR Code Option Card
                              Expanded(
                                child: InkWell(
                                  onTap: () => setState(() => _selectedPaymentMethod = 'QR Code'),
                                  borderRadius: BorderRadius.circular(12),
                                  child: Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: _selectedPaymentMethod == 'QR Code' ? const Color(0xFFEFF6FF) : const Color(0xFFF8FAFC),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: _selectedPaymentMethod == 'QR Code' ? const Color(0xFF2563EB) : const Color(0xFFE2E8F0),
                                        width: _selectedPaymentMethod == 'QR Code' ? 2 : 1,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.qr_code_2_rounded,
                                          color: _selectedPaymentMethod == 'QR Code' ? const Color(0xFF2563EB) : const Color(0xFF64748B),
                                        ),
                                        const SizedBox(width: 8),
                                        const Text('QR Code', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),

                              // Collect Cash Option Card
                              Expanded(
                                child: InkWell(
                                  onTap: () => setState(() => _selectedPaymentMethod = 'Cash'),
                                  borderRadius: BorderRadius.circular(12),
                                  child: Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: _selectedPaymentMethod == 'Cash' ? const Color(0xFFF0FDF4) : const Color(0xFFF8FAFC),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: _selectedPaymentMethod == 'Cash' ? const Color(0xFF16A34A) : const Color(0xFFE2E8F0),
                                        width: _selectedPaymentMethod == 'Cash' ? 2 : 1,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.payments_outlined,
                                          color: _selectedPaymentMethod == 'Cash' ? const Color(0xFF16A34A) : const Color(0xFF64748B),
                                        ),
                                        const SizedBox(width: 8),
                                        const Text('Collect Cash', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 14),

                          // Dynamic QR Code Display / Cash Box
                          if (_selectedPaymentMethod == 'QR Code') ...[
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: const Color(0xFFBFDBFE)),
                              ),
                              child: Column(
                                children: [
                                  const Text('Scan & Pay via UPI / QR Code', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF1E40AF))),
                                  const SizedBox(height: 8),

                                  // QR Code Visualization Grid
                                  Container(
                                    width: 140,
                                    height: 140,
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: const Color(0xFF0B1953), width: 2),
                                      boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 4)],
                                    ),
                                    child: Stack(
                                      alignment: Alignment.center,
                                      children: [
                                        GridView.count(
                                          crossAxisCount: 7,
                                          mainAxisSpacing: 3,
                                          crossAxisSpacing: 3,
                                          children: List.generate(49, (i) {
                                            final isCorner = (i < 3 || (i >= 4 && i < 7) || i == 7 || i == 13 || i == 14 || i == 20 || i >= 35 && i <= 37 || i == 42 || i == 43);
                                            final isRandomDot = (i * 17 + 3) % 5 == 0;
                                            return Container(
                                              decoration: BoxDecoration(
                                                color: (isCorner || isRandomDot) ? const Color(0xFF0B1953) : Colors.transparent,
                                                borderRadius: BorderRadius.circular(2),
                                              ),
                                            );
                                          }),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.all(4),
                                          decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, border: Border.all(color: const Color(0xFF2563EB))),
                                          child: const Icon(Icons.qr_code_2, size: 20, color: Color(0xFF2563EB)),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'UPI ID: localpro.${job.workerName.toLowerCase().replaceAll(' ', '')}@upi',
                                    style: const TextStyle(fontSize: 11, fontFamily: 'monospace', color: Color(0xFF475569)),
                                  ),
                                  Text(
                                    'Amount Payable: ₹${job.calculatedAmount.toStringAsFixed(0)}',
                                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF16A34A)),
                                  ),
                                ],
                              ),
                            ),
                          ] else ...[
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF0FDF4),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: const Color(0xFF86EFAC)),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.money, color: Color(0xFF16A34A), size: 28),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Text('Cash Collection Selected', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF15803D))),
                                        Text('Hand over ₹${job.calculatedAmount.toStringAsFixed(0)} in cash directly to ${job.workerName}.',
                                            style: const TextStyle(fontSize: 11, color: Color(0xFF166534))),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],

                          const SizedBox(height: 16),

                          // Complete Payment Button
                          SizedBox(
                            width: double.infinity,
                            height: 48,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF16A34A),
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              onPressed: _isProcessingPayment
                                  ? null
                                  : () async {
                                      setState(() => _isProcessingPayment = true);
                                      final api = Provider.of<LocalProApiService>(context, listen: false);
                                      await api.completeBookingWithPayment(
                                        bookingId: job.id,
                                        paymentMethod: _selectedPaymentMethod,
                                        amount: job.calculatedAmount,
                                      );
                                      setState(() => _isProcessingPayment = false);

                                      if (context.mounted) {
                                        RatingReviewDialog.show(context, job);
                                      }
                                    },
                              child: _isProcessingPayment
                                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                                  : Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(_selectedPaymentMethod == 'QR Code' ? Icons.qr_code : Icons.check_circle, size: 18),
                                        const SizedBox(width: 8),
                                        Text(
                                          _selectedPaymentMethod == 'QR Code' ? 'Pay ₹${job.calculatedAmount.toStringAsFixed(0)} via QR & Complete' : 'Confirm Cash Paid & Complete',
                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                        ),
                                      ],
                                    ),
                            ),
                          ),
                        ],

                        // RATING & REVIEW SECTION (When status is completed)
                        if (job.status == BookingStatus.completed) ...[
                          const SizedBox(height: 16),
                          const Divider(height: 1),
                          const SizedBox(height: 12),

                          if (job.isReviewed) ...[
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF0FDF4),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: const Color(0xFF86EFAC)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(Icons.star, color: Colors.amber, size: 18),
                                      const SizedBox(width: 4),
                                      Text(
                                        'Rating Given: ${job.reviewRating.toStringAsFixed(1)} ★',
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF15803D)),
                                      ),
                                    ],
                                  ),
                                  if (job.reviewComment.isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text('"${job.reviewComment}"', style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic, color: Color(0xFF475569))),
                                  ],
                                ],
                              ),
                            ),
                          ] else ...[
                            SizedBox(
                              width: double.infinity,
                              height: 44,
                              child: ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFFEAB308),
                                  foregroundColor: const Color(0xFF0F172A),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                                icon: const Icon(Icons.star, size: 18),
                                label: const Text('Rate & Review Professional', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                onPressed: () {
                                  RatingReviewDialog.show(context, job);
                                },
                              ),
                            ),
                          ],
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                ],

                // 5. WORKER CONTACT CARD
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: LocalProColors.surfaceContainerLowest,
                    borderRadius: BorderRadius.circular(LocalProRadii.xl),
                    border: Border.all(color: LocalProColors.surfaceContainerHighest),
                    boxShadow: LocalProShadows.card,
                  ),
                  child: Row(
                    children: [
                      ProfessionalAvatar(
                        photoUrl: job.workerAvatar,
                        name: job.workerName,
                        radius: 26,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              job.workerName,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                            ),
                            Text(
                              job.workerTitle,
                              style: const TextStyle(color: LocalProColors.onSurfaceVariant, fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                      IconButton.filled(
                        style: IconButton.styleFrom(backgroundColor: LocalProColors.primaryContainer),
                        icon: const Icon(Icons.phone, color: Colors.white, size: 20),
                        onPressed: () => _makePhoneCall(context, job.workerId, job.workerName),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        style: IconButton.styleFrom(backgroundColor: LocalProColors.tertiaryContainer),
                        icon: const Icon(Icons.chat_bubble, color: Colors.white, size: 20),
                        onPressed: () => _openWorkerChat(context),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // 6. PROGRESS TIMELINE STEPPER
                Text(
                  'Job Progress Timeline',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 16),

                ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: steps.length,
                  itemBuilder: (context, index) {
                    final isDone = index <= currentStep;
                    final isCurrent = index == currentStep;
                    final step = steps[index];

                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Column(
                          children: [
                            Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: isDone ? LocalProColors.primary : LocalProColors.surfaceContainerHigh,
                                border: isCurrent ? Border.all(color: LocalProColors.tertiaryFixed, width: 3) : null,
                              ),
                              child: isDone
                                  ? const Icon(Icons.check, size: 14, color: Colors.white)
                                  : null,
                            ),
                            if (index < steps.length - 1)
                              Container(
                                width: 2,
                                height: 36,
                                color: index < currentStep ? LocalProColors.primary : LocalProColors.outlineVariant,
                              ),
                          ],
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                step['title']!,
                                style: TextStyle(
                                  fontWeight: isCurrent ? FontWeight.bold : FontWeight.w600,
                                  color: isDone ? LocalProColors.onSurface : LocalProColors.outline,
                                  fontSize: 15,
                                ),
                              ),
                              Text(
                                step['desc']!,
                                style: const TextStyle(color: LocalProColors.onSurfaceVariant, fontSize: 12),
                              ),
                              const SizedBox(height: 20),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildDynamicStatusHeader(BuildContext context, BookingJob job) {
    Color bg = const Color(0xFF0B1953);
    String title = 'Request Sent';
    String message = 'Searching for professional response...';

    switch (job.status) {
      case BookingStatus.requested:
        bg = const Color(0xFFD97706);
        title = 'Booking Request Sent';
        message = 'Searching for professional response...';
        break;
      case BookingStatus.accepted:
        bg = const Color(0xFF059669);
        title = '✅ Offer Accepted';
        message = '${job.workerName} accepted your service request.';
        break;
      case BookingStatus.rejected:
        bg = const Color(0xFFDC2626);
        title = '❌ Request Rejected';
        message = 'The professional is unavailable for this request.';
        break;
      case BookingStatus.onTheWay:
        bg = const Color(0xFF2563EB);
        title = '🚗 Professional On The Way';
        message = 'Live tracking enabled. ETA: $_etaMinutes mins';
        break;
      case BookingStatus.arrived:
        bg = const Color(0xFF059669);
        title = '📍 Professional Arrived';
        message = '${job.workerName} has arrived at your service location.';
        break;
      case BookingStatus.inService:
        bg = const Color(0xFF7C3AED);
        title = '🔧 Service In Progress';
        message = 'Professional is performing the requested service.';
        break;
      case BookingStatus.finished:
      case BookingStatus.completed:
        bg = const Color(0xFF16A34A);
        title = '✅ Service Finished';
        message = 'Work complete! Total: ₹${job.calculatedAmount.toStringAsFixed(0)}';
        break;
      case BookingStatus.cancelled:
        bg = const Color(0xFFDC2626);
        title = '❌ Booking Cancelled';
        message = 'This booking request was cancelled.';
        break;
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        boxShadow: LocalProShadows.card,
      ),
      child: Row(
        children: [
          if (job.status == BookingStatus.requested)
            const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
            )
          else
            const Icon(Icons.verified, color: Colors.white, size: 28),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 2),
                Text(
                  message,
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInvoiceRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 13, color: Color(0xFF64748B))),
          Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
        ],
      ),
    );
  }
}
