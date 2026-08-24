import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/scheduler.dart';
import 'package:http/http.dart' as http;
import '../models/localpro_models.dart';
import '../constants/service_category_constants.dart';
import 'session_persistence_service.dart';
import 'notification_service.dart';
import 'firebase_metrics_service.dart';

class LocalProApiService extends ChangeNotifier {
  static String get baseUrl {
    if (kIsWeb) {
      final origin = Uri.base.origin;
      if (origin.isNotEmpty && origin != 'null') {
        return origin;
      }
      return 'http://localhost:8000';
    }
    if (defaultTargetPlatform == TargetPlatform.android) return 'http://10.0.2.2:8000';
    return 'http://127.0.0.1:8000';
  }

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  ProblemAnalysisResult? _currentAnalysis;
  ProblemAnalysisResult? get currentAnalysis => _currentAnalysis;

  List<WorkerProfile> _matchedWorkers = [];
  List<WorkerProfile> get matchedWorkers => _matchedWorkers;

  final List<BookingJob> _activeBookings = [];
  List<BookingJob> get activeBookings => List.unmodifiable(_activeBookings);

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _bookingsSubscription;

  LocalProApiService() {
    _initFirestoreListener();
  }

  @override
  void dispose() {
    _bookingsSubscription?.cancel();
    super.dispose();
  }

  void _notifySafely() {
    if (!hasListeners) return;
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (hasListeners) notifyListeners();
      });
    } else {
      notifyListeners();
    }
  }

  void _initFirestoreListener() {
    if (Firebase.apps.isEmpty) return;

    FirebaseAuth.instance.authStateChanges().listen((user) {
      if (user != null) {
        listenToUserBookings(user.uid);
      } else {
        _bookingsSubscription?.cancel();
        _activeBookings.clear();
        _notifySafely();
      }
    });
  }

  /// Listens in real-time to active & historical Firestore bookings for the current user
  void listenToUserBookings(String uid) {
    if (Firebase.apps.isEmpty || uid.isEmpty) return;

    _bookingsSubscription?.cancel();
    final firestore = FirebaseFirestore.instance;

    // Listen to bookings where user is either customer or professional

    _bookingsSubscription = firestore
        .collection('bookings')
        .snapshots()
        .listen((snapshot) {
      final List<BookingJob> loadedJobs = [];
      for (final doc in snapshot.docs) {
        final data = doc.data();
        final cId = data['customerId'] as String? ?? data['customerUid'] as String? ?? '';
        final wId = data['professionalId'] as String? ?? data['workerId'] as String? ?? '';

        if (cId == uid || wId == uid) {
          loadedJobs.add(BookingJob.fromFirestore(doc.id, data));
        }
      }

      // Sort newest first
      loadedJobs.sort((a, b) => b.createdAt.compareTo(a.createdAt));

      _activeBookings.clear();
      _activeBookings.addAll(loadedJobs);
      _notifySafely();
    }, onError: (e) {
      debugPrint('LocalProApiService: Error listening to bookings ($e)');
    });
  }

  /// Classifies natural language problem description via FastAPI backend or local NLP fallback
  Future<ProblemAnalysisResult> classifyProblem(String description) async {
    _isLoading = true;
    _errorMessage = null;
    _notifySafely();

    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/ai/classify'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'problem_description': description}),
      ).timeout(const Duration(seconds: 4));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        _currentAnalysis = ProblemAnalysisResult(
          issueTitle: data['issue_title'] as String? ?? 'Identified Issue',
          problemSummary: data['problem_summary'] as String? ?? description,
          category: data['category'] as String? ?? 'General',
          urgency: data['urgency'] as String? ?? 'MEDIUM',
          priceMin: (data['price_min'] as num?)?.toDouble() ?? 35.0,
          priceMax: (data['price_max'] as num?)?.toDouble() ?? 75.0,
          estimatedDurationHours: (data['estimated_duration_hours'] as num?)?.toDouble() ?? 1.5,
          requiredSkills: (data['required_skills'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [],
        );
        _isLoading = false;
        _notifySafely();
        return _currentAnalysis!;
      }
    } catch (e) {
      debugPrint('FastAPI classification error ($e). Using local NLP classifier.');
    }

    _currentAnalysis = _analyzeProblemLocally(description);
    _isLoading = false;
    _notifySafely();
    return _currentAnalysis!;
  }

  /// Gets matched workers for a given category & problem description
  Future<List<WorkerProfile>> getMatchedWorkers(
    String category, {
    String? categoryId,
    String? problemText,
  }) async {
    _isLoading = true;
    _notifySafely();

    final List<WorkerProfile> realWorkers = [];
    final targetCatId = categoryId != null && categoryId.isNotEmpty
        ? ServiceCategoryConstants.normalizeId(categoryId)
        : ServiceCategoryConstants.normalizeId(category);

    // 1. Fetch from Firestore workers and professionals collection first
    if (Firebase.apps.isNotEmpty) {
      try {
        final snap = await FirebaseFirestore.instance.collection('workers').get();
        for (final doc in snap.docs) {
          realWorkers.add(WorkerProfile.fromJson({'id': doc.id, 'uid': doc.id, ...doc.data()}));
        }
        final proSnap = await FirebaseFirestore.instance.collection('professionals').get();
        for (final doc in proSnap.docs) {
          if (!realWorkers.any((w) => w.id == doc.id)) {
            realWorkers.add(WorkerProfile.fromJson({'id': doc.id, 'uid': doc.id, ...doc.data()}));
          }
        }
      } catch (e) {
        debugPrint('Firestore workers fetch notice: $e');
      }
    }

    // 2. Fetch from FastAPI backend /api/workers
    try {
      final res = await http.get(Uri.parse('$baseUrl/api/workers')).timeout(const Duration(seconds: 3));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final list = data['workers'] as List<dynamic>? ?? [];
        for (final item in list) {
          if (item is Map<String, dynamic>) {
            realWorkers.add(WorkerProfile.fromJson(item));
          }
        }
      }
    } catch (_) {}

    // 3. Fetch locally registered workers
    try {
      final localRegistered = await SessionPersistenceService.instance.getRegisteredWorkersLocally();
      for (final raw in localRegistered) {
        final w = WorkerProfile.fromJson(raw);
        if (!realWorkers.any((existing) => existing.id == w.id)) {
          realWorkers.add(w);
        }
      }
    } catch (e) {
      debugPrint('Error loading local registered workers: $e');
    }

    // 4. Strict categoryId filtering & UID Deduplication
    final Map<String, WorkerProfile> uniqueMap = {};
    for (final w in realWorkers) {
      final matchesCategory = w.categoryIds.contains(targetCatId) ||
          w.primaryCategoryId == targetCatId ||
          ServiceCategoryConstants.normalizeId(w.category) == targetCatId;

      if (matchesCategory && w.isAvailable) {
        uniqueMap[w.id] = w;
      }
    }

    _matchedWorkers = uniqueMap.values.toList();
    _isLoading = false;
    _notifySafely();
    return _matchedWorkers;
  }

  /// Creates a real Firestore booking document with status requested
  Future<BookingJob> createBooking({
    required WorkerProfile worker,
    required String problemText,
    required String address,
    double latitude = 12.9352,
    double longitude = 77.6245,
    String? customerPhone,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    final customerUid = user?.uid ?? 'cust_${DateTime.now().millisecondsSinceEpoch}';
    final customerName = user?.displayName?.isNotEmpty == true
        ? user!.displayName!
        : (user?.email?.contains('@') == true ? user!.email!.split('@').first : 'Customer');

    // Requirement 13: Final Backend Validation prior to Booking Creation
    if (Firebase.apps.isNotEmpty && worker.id.isNotEmpty) {
      try {
        final workerSnap = await FirebaseFirestore.instance.collection('workers').doc(worker.id).get();
        if (workerSnap.exists && workerSnap.data() != null) {
          final data = workerSnap.data()!;
          final isOnline = data['isOnline'] == true || data['isAvailable'] == true;
          final isAvailable = data['isAvailable'] == true;
          final activeBookingId = data['activeBookingId'] as String? ?? '';
          if (!isOnline || !isAvailable || activeBookingId.isNotEmpty) {
            debugPrint('[LOCALPRO] BOOK NOW VALIDATION FAILED: Professional ${worker.id} is no longer online/available.');
            throw Exception('This professional is currently unavailable. Please select another professional.');
          }
        }
      } catch (e) {
        if (e.toString().contains('unavailable')) {
          rethrow;
        }
      }
    }

    final bookingRef = Firebase.apps.isNotEmpty
        ? FirebaseFirestore.instance.collection('bookings').doc()
        : null;

    final bookingId = bookingRef?.id ?? 'BK-${DateTime.now().millisecondsSinceEpoch}';

    final job = BookingJob(
      id: bookingId,
      customerId: customerUid,
      customerName: customerName,
      customerPhone: customerPhone ?? '',
      workerId: worker.id,
      workerName: worker.name,
      workerAvatar: worker.profilePhotoUrl,
      workerTitle: worker.title,
      category: worker.category,
      serviceName: worker.category,
      status: BookingStatus.requested,
      problemText: problemText,
      hourlyRateAtBooking: worker.hourlyRate,
      calculatedAmount: 0.0,
      totalCost: worker.hourlyRate,
      address: address,
      customerLatitude: latitude,
      customerLongitude: longitude,
      workerLatitude: worker.latitude > 0 ? worker.latitude : 12.9380,
      workerLongitude: worker.longitude > 0 ? worker.longitude : 77.6280,
      requestedAt: DateTime.now(),
    );

    if (bookingRef != null) {
      final docData = job.toFirestore();
      docData['bookingId'] = bookingId;
      docData['customerId'] = customerUid;
      docData['professionalId'] = worker.id;
      docData['workerId'] = worker.id;
      docData['status'] = BookingStatus.requested.value;
      docData['requestedAt'] = FieldValue.serverTimestamp();
      docData['createdAt'] = FieldValue.serverTimestamp();
      docData['updatedAt'] = FieldValue.serverTimestamp();

      await bookingRef.set(docData);

      // Send initial notification
      await NotificationService().sendNotificationForStatus(
        uid: customerUid,
        bookingId: bookingId,
        newStatus: BookingStatus.requested,
      );

      await NotificationService().sendNotificationForStatus(
        uid: worker.id,
        bookingId: bookingId,
        newStatus: BookingStatus.requested,
      );
    }

    _activeBookings.insert(0, job);
    _notifySafely();
    return job;
  }

  /// Atomic acceptance transaction: Prevents double-acceptance by multiple professionals
  Future<bool> acceptBookingAtomic({
    required String bookingId,
    required String professionalId,
    required String professionalName,
    String? professionalPhone,
  }) async {
    if (Firebase.apps.isEmpty) return false;

    final bookingRef = FirebaseFirestore.instance.collection('bookings').doc(bookingId);

    try {
      final success = await FirebaseFirestore.instance.runTransaction<bool>((transaction) async {
        final snapshot = await transaction.get(bookingRef);
        if (!snapshot.exists) {
          throw Exception('Booking document not found.');
        }

        final currentStatus = snapshot.data()?['status'] as String? ?? '';
        final assignedWorkerId = snapshot.data()?['professionalId'] as String? ?? snapshot.data()?['workerId'] as String? ?? '';

        // Prevent double-acceptance: Allow if requested, or if already assigned to this worker
        if (currentStatus != 'requested' && assignedWorkerId != professionalId) {
          throw Exception('Booking is no longer available or already accepted by another professional.');
        }

        transaction.update(bookingRef, {
          'status': BookingStatus.accepted.value,
          'professionalId': professionalId,
          'workerId': professionalId,
          'professionalName': professionalName,
          'workerName': professionalName,
          if (professionalPhone != null && professionalPhone.isNotEmpty) 'professionalPhone': professionalPhone,
          'acceptedAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });

        return true;
      });

      if (success) {
        // Requirement 16: Set isAvailable = false and link activeBookingId upon offer acceptance
        try {
          await FirebaseFirestore.instance.collection('workers').doc(professionalId).set({
            'isAvailable': false,
            'isOnline': false,
            'activeBookingId': bookingId,
            'updatedAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));

          try {
            await FirebaseFirestore.instance.collection('professionals').doc(professionalId).set({
              'isAvailable': false,
              'isOnline': false,
              'activeBookingId': bookingId,
              'updatedAt': FieldValue.serverTimestamp(),
            }, SetOptions(merge: true));
          } catch (_) {}

          final localWorkers = await SessionPersistenceService.instance.getRegisteredWorkersLocally();
          for (int i = 0; i < localWorkers.length; i++) {
            if (localWorkers[i]['id'] == professionalId || localWorkers[i]['uid'] == professionalId) {
              localWorkers[i]['isAvailable'] = false;
              localWorkers[i]['isOnline'] = false;
              localWorkers[i]['activeBookingId'] = bookingId;
              await SessionPersistenceService.instance.saveRegisteredWorkerLocally(localWorkers[i]);
            }
          }
        } catch (_) {}

        final doc = await bookingRef.get();
        final custId = doc.data()?['customerId'] as String? ?? '';
        if (custId.isNotEmpty) {
          await NotificationService().sendNotificationForStatus(
            uid: custId,
            bookingId: bookingId,
            newStatus: BookingStatus.accepted,
          );
        }
      }

      return success;
    } catch (e) {
      debugPrint('LocalProApiService: Transaction double-acceptance prevention error ($e)');
      rethrow;
    }
  }

  /// Professional rejects booking request
  Future<bool> rejectBooking({required String bookingId, required String professionalId}) async {
    if (Firebase.apps.isEmpty) return false;
    try {
      final docRef = FirebaseFirestore.instance.collection('bookings').doc(bookingId);
      final doc = await docRef.get();

      await docRef.update({
        'status': BookingStatus.rejected.value,
        'rejectedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      final custId = doc.data()?['customerId'] as String? ?? '';
      if (custId.isNotEmpty) {
        await NotificationService().sendNotificationForStatus(
          uid: custId,
          bookingId: bookingId,
          newStatus: BookingStatus.rejected,
        );
      }
      return true;
    } catch (e) {
      debugPrint('Error rejecting booking: $e');
      return false;
    }
  }

  /// Professional presses START TRAVEL -> status on_the_way
  Future<bool> startTravel({required String bookingId}) async {
    return _updateBookingStatus(
      bookingId: bookingId,
      newStatus: BookingStatus.onTheWay,
      timestampField: 'onTheWayAt',
    );
  }

  /// Professional presses I HAVE ARRIVED -> status arrived
  Future<bool> markArrived({required String bookingId}) async {
    return _updateBookingStatus(
      bookingId: bookingId,
      newStatus: BookingStatus.arrived,
      timestampField: 'arrivedAt',
    );
  }

  /// Professional presses START SERVICE -> status in_service
  Future<bool> startService({required String bookingId}) async {
    return _updateBookingStatus(
      bookingId: bookingId,
      newStatus: BookingStatus.inService,
      timestampField: 'serviceStartedAt',
    );
  }

  /// Professional presses FINISHED -> calculates billable duration & amount based on server timestamps & hourlyRateAtBooking
  Future<bool> finishService({required String bookingId}) async {
    if (Firebase.apps.isEmpty) return false;

    try {
      final docRef = FirebaseFirestore.instance.collection('bookings').doc(bookingId);
      final docSnap = await docRef.get();
      if (!docSnap.exists) return false;

      final data = docSnap.data()!;

      // Retrieve start timestamp (prefer serviceStartedAt, fallback to arrivedAt)
      final startTsRaw = data['serviceStartedAt'] ?? data['arrivedAt'] ?? data['acceptedAt'];
      DateTime startTs = DateTime.now();

      if (startTsRaw is Timestamp) {
        startTs = startTsRaw.toDate();
      } else if (startTsRaw is DateTime) {
        startTs = startTsRaw;
      } else if (startTsRaw is int) {
        startTs = DateTime.fromMillisecondsSinceEpoch(startTsRaw);
      }

      final finishTs = DateTime.now();
      final durationSeconds = finishTs.difference(startTs).inSeconds.clamp(0, 86400);
      final durationMinutes = (durationSeconds / 60.0).ceil().clamp(1, 1440);
      final durationHours = double.parse((durationMinutes / 60.0).toStringAsFixed(2));

      // Read professional hourly rate recorded at time of booking
      final hourlyRate = (data['hourlyRateAtBooking'] as num?)?.toDouble() ??
          (data['professionalHourlyRate'] as num?)?.toDouble() ??
          500.0;

      // Exact billable amount calculation: rate * (minutes / 60)
      final rawAmount = hourlyRate * (durationMinutes / 60.0);
      final calculatedAmount = double.parse(rawAmount.toStringAsFixed(2));

      await docRef.update({
        'status': BookingStatus.finished.value,
        'finishedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        'serviceDurationSeconds': durationSeconds,
        'serviceDurationMinutes': durationMinutes,
        'serviceDurationHours': durationHours,
        'calculatedAmount': calculatedAmount,
        'totalCost': calculatedAmount,
      });

      final proId = data['professionalId'] as String? ?? data['workerId'] as String? ?? '';
      if (proId.isNotEmpty) {
        await FirebaseMetricsService().clearWorkerActiveBooking(workerId: proId, setAvailable: true);
      }

      final custId = data['customerId'] as String? ?? '';
      if (custId.isNotEmpty) {
        await NotificationService().sendNotificationForStatus(
          uid: custId,
          bookingId: bookingId,
          newStatus: BookingStatus.finished,
        );
      }
      return true;
    } catch (e) {
      debugPrint('Error finishing service & calculating billing: $e');
      return false;
    }
  }

  /// Mark booking as completed with payment details (QR Code or Cash)
  Future<bool> completeBookingWithPayment({
    required String bookingId,
    required String paymentMethod, // 'QR Code' or 'Cash'
    required double amount,
  }) async {
    if (Firebase.apps.isNotEmpty) {
      try {
        final docRef = FirebaseFirestore.instance.collection('bookings').doc(bookingId);
        final doc = await docRef.get();

        await docRef.update({
          'status': BookingStatus.completed.value,
          'paymentMethod': paymentMethod,
          'paymentStatus': 'paid',
          'calculatedAmount': amount > 0 ? amount : doc.data()?['calculatedAmount'] ?? 0.0,
          'completedAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });

        final proId = doc.data()?['professionalId'] as String? ?? doc.data()?['workerId'] as String? ?? '';
        if (proId.isNotEmpty) {
          await FirebaseMetricsService().clearWorkerActiveBooking(workerId: proId, setAvailable: true);
        }

        final custId = doc.data()?['customerId'] as String? ?? '';
        if (custId.isNotEmpty) {
          await NotificationService().sendNotificationForStatus(
            uid: custId,
            bookingId: bookingId,
            newStatus: BookingStatus.completed,
          );
        }
      } catch (e) {
        debugPrint('Error updating booking payment status: $e');
      }
    }

    final jobIndex = _activeBookings.indexWhere((b) => b.id == bookingId);
    if (jobIndex != -1) {
      _activeBookings[jobIndex].status = BookingStatus.completed;
      _notifySafely();
    }
    return true;
  }

  /// Submit rating and review for a specific professional after job completion
  Future<bool> submitProfessionalRatingAndReview({
    required String bookingId,
    required String workerId,
    required String workerName,
    required String customerId,
    required String customerName,
    required double ratingStars,
    required String comment,
    List<String> feedbackTags = const [],
  }) async {
    final success = await FirebaseMetricsService().updateProfessionalRatingAndReview(
      bookingId: bookingId,
      workerId: workerId,
      workerName: workerName,
      customerId: customerId,
      customerName: customerName,
      ratingStars: ratingStars,
      comment: comment,
      feedbackTags: feedbackTags,
    );

    _notifySafely();
    return success;
  }

  /// Mark booking as completed
  Future<bool> completeBooking({required String bookingId}) async {
    return completeBookingWithPayment(
      bookingId: bookingId,
      paymentMethod: 'Standard Payment',
      amount: 0.0,
    );
  }

  /// Cancel booking
  void cancelBooking(String bookingId) {
    if (Firebase.apps.isNotEmpty) {
      FirebaseFirestore.instance.collection('bookings').doc(bookingId).get().then((doc) {
        if (doc.exists && doc.data() != null) {
          final proId = doc.data()?['professionalId'] as String? ?? doc.data()?['workerId'] as String? ?? '';
          if (proId.isNotEmpty) {
            FirebaseMetricsService().clearWorkerActiveBooking(workerId: proId, setAvailable: true);
          }
        }
      });
      FirebaseFirestore.instance.collection('bookings').doc(bookingId).update({
        'status': BookingStatus.cancelled.value,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }

    final jobIndex = _activeBookings.indexWhere((b) => b.id == bookingId);
    if (jobIndex != -1) {
      _activeBookings[jobIndex].status = BookingStatus.cancelled;
      _notifySafely();
    }
  }

  Future<bool> _updateBookingStatus({
    required String bookingId,
    required BookingStatus newStatus,
    required String timestampField,
  }) async {
    if (Firebase.apps.isEmpty) return false;
    try {
      final docRef = FirebaseFirestore.instance.collection('bookings').doc(bookingId);
      final doc = await docRef.get();

      await docRef.update({
        'status': newStatus.value,
        timestampField: FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      final proId = doc.data()?['professionalId'] as String? ?? doc.data()?['workerId'] as String? ?? '';
      if (proId.isNotEmpty) {
        await FirebaseMetricsService().clearWorkerActiveBooking(workerId: proId, setAvailable: true);
      }

      final custId = doc.data()?['customerId'] as String? ?? '';
      if (custId.isNotEmpty) {
        await NotificationService().sendNotificationForStatus(
          uid: custId,
          bookingId: bookingId,
          newStatus: newStatus,
        );
      }
      return true;
    } catch (e) {
      debugPrint('Error updating booking status to ${newStatus.value}: $e');
      return false;
    }
  }

  ProblemAnalysisResult _analyzeProblemLocally(String input) {
    final lower = input.toLowerCase();
    String category = 'General Maintenance';
    String title = 'General Repair Issue';
    String summary = 'Issue detected from prompt description.';
    String urgency = 'MEDIUM';
    double minPrice = 35.0;
    double maxPrice = 75.0;
    List<String> skills = ['Inspection', 'General Repair'];

    if (lower.contains('leak') || lower.contains('water') || lower.contains('pipe') || lower.contains('sink')) {
      category = 'Plumbing';
      title = 'Plumbing Leak / Pipe Malfunction';
      summary = 'Water leakage or pipe pressure failure detected in plumbing system.';
      urgency = lower.contains('overflow') || lower.contains('urgent') ? 'EMERGENCY' : 'HIGH';
      minPrice = 45.0;
      maxPrice = 90.0;
      skills = ['Pipe Fitting', 'Leak Detection', 'Sanitary Repair'];
    } else if (lower.contains('ac') || lower.contains('cool') || lower.contains('air') || lower.contains('chilling')) {
      category = 'AC Repair';
      title = 'AC Cooling / Compressor Fault';
      summary = 'Air conditioner unit operating without sufficient cooling output.';
      urgency = 'HIGH';
      minPrice = 50.0;
      maxPrice = 120.0;
      skills = ['Gas Refilling', 'Compressor Check', 'Filter Cleaning'];
    } else if (lower.contains('fan') || lower.contains('light') || lower.contains('wire') || lower.contains('power') || lower.contains('spark')) {
      category = 'Electrical';
      title = 'Electrical Circuit / Appliance Issue';
      summary = 'Short circuit, switch failure, or power disruption detected.';
      urgency = lower.contains('spark') ? 'EMERGENCY' : 'HIGH';
      minPrice = 40.0;
      maxPrice = 85.0;
      skills = ['Wiring Diagnostics', 'Circuit Repair', 'Safety Inspection'];
    } else if (lower.contains('clean') || lower.contains('wash') || lower.contains('dust')) {
      category = 'Cleaning';
      title = 'Deep Cleaning Service';
      summary = 'Standard or deep sanitation requested for residential/office space.';
      urgency = 'LOW';
      minPrice = 30.0;
      maxPrice = 60.0;
      skills = ['Sanitation', 'Deep Scrubbing', 'Vacuuming'];
    }

    return ProblemAnalysisResult(
      issueTitle: title,
      problemSummary: summary,
      category: category,
      urgency: urgency,
      priceMin: minPrice,
      priceMax: maxPrice,
      estimatedDurationHours: 1.5,
      requiredSkills: skills,
    );
  }
}

