enum BookingStatus {
  requested,
  accepted,
  rejected,
  onTheWay,
  arrived,
  inService,
  finished,
  completed,
  cancelled,
}

extension BookingStatusExtension on BookingStatus {
  String get value {
    switch (this) {
      case BookingStatus.requested: return 'requested';
      case BookingStatus.accepted: return 'accepted';
      case BookingStatus.rejected: return 'rejected';
      case BookingStatus.onTheWay: return 'on_the_way';
      case BookingStatus.arrived: return 'arrived';
      case BookingStatus.inService: return 'in_service';
      case BookingStatus.finished: return 'finished';
      case BookingStatus.completed: return 'completed';
      case BookingStatus.cancelled: return 'cancelled';
    }
  }

  String get displayName {
    switch (this) {
      case BookingStatus.requested:
        return 'Request Sent';
      case BookingStatus.accepted:
        return 'Accepted';
      case BookingStatus.rejected:
        return 'Rejected';
      case BookingStatus.onTheWay:
        return 'Professional On The Way';
      case BookingStatus.arrived:
        return 'Professional Arrived';
      case BookingStatus.inService:
        return 'Service In Progress';
      case BookingStatus.finished:
        return 'Service Finished';
      case BookingStatus.completed:
        return 'Job Completed';
      case BookingStatus.cancelled:
        return 'Cancelled';
    }
  }

  int get stepIndex {
    switch (this) {
      case BookingStatus.requested:
        return 0;
      case BookingStatus.accepted:
        return 1;
      case BookingStatus.onTheWay:
        return 2;
      case BookingStatus.arrived:
        return 3;
      case BookingStatus.inService:
        return 4;
      case BookingStatus.finished:
        return 5;
      case BookingStatus.completed:
        return 6;
      case BookingStatus.rejected:
      case BookingStatus.cancelled:
        return -1;
    }
  }

  static BookingStatus parse(String? raw) {
    if (raw == null) return BookingStatus.requested;
    final s = raw.toLowerCase().trim();
    switch (s) {
      case 'accepted': return BookingStatus.accepted;
      case 'rejected': return BookingStatus.rejected;
      case 'on_the_way':
      case 'ontheway':
      case 'on-the-way':
        return BookingStatus.onTheWay;
      case 'arrived': return BookingStatus.arrived;
      case 'in_service':
      case 'inservice':
      case 'in_progress':
      case 'inprogress':
        return BookingStatus.inService;
      case 'finished': return BookingStatus.finished;
      case 'completed': return BookingStatus.completed;
      case 'cancelled': return BookingStatus.cancelled;
      case 'requested':
      case 'pending':
      default:
        return BookingStatus.requested;
    }
  }
}

class UserAddress {
  final String id;
  final String label; // Home, Office, Other
  final String formattedAddress;
  final String city;
  final String state;
  final String postalCode;
  final double latitude;
  final double longitude;
  final bool isDefault;

  const UserAddress({
    required this.id,
    required this.label,
    required this.formattedAddress,
    this.city = '',
    this.state = '',
    this.postalCode = '',
    required this.latitude,
    required this.longitude,
    this.isDefault = false,
  });

  factory UserAddress.fromJson(Map<String, dynamic> json) {
    return UserAddress(
      id: json['id'] as String? ?? 'addr_${DateTime.now().millisecondsSinceEpoch}',
      label: json['label'] as String? ?? json['addressLabel'] as String? ?? 'Home',
      formattedAddress: json['formattedAddress'] as String? ?? json['fullAddress'] as String? ?? json['address'] as String? ?? '',
      city: json['city'] as String? ?? '',
      state: json['state'] as String? ?? '',
      postalCode: json['postalCode'] as String? ?? json['pincode'] as String? ?? '',
      latitude: (json['latitude'] as num?)?.toDouble() ?? (json['lat'] as num?)?.toDouble() ?? 12.9352,
      longitude: (json['longitude'] as num?)?.toDouble() ?? (json['lng'] as num?)?.toDouble() ?? 77.6245,
      isDefault: json['isDefault'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'label': label,
      'formattedAddress': formattedAddress,
      'fullAddress': formattedAddress,
      'city': city,
      'state': state,
      'postalCode': postalCode,
      'latitude': latitude,
      'longitude': longitude,
      'isDefault': isDefault,
    };
  }
}

class WorkerProfile {
  final String id;
  final String name;
  final String title;
  final String category;
  final String primaryCategoryId;
  final List<String> categoryIds;
  final String profilePhotoUrl;
  final String profilePhotoPath;
  final double rating;
  final int trustScore;
  final int matchScorePercent;
  final double distanceKm;
  final double hourlyRate;
  final bool isVerified;
  final String verificationStatus; // 'pending', 'verified', 'rejected', 'suspended'
  final bool isAvailable;
  final List<String> skills;
  final String bio;
  final int completedJobs;
  final double latitude;
  final double longitude;
  final double serviceRadiusKm;
  final double travelRatePerKm;
  final int etaMinutes;

  const WorkerProfile({
    required this.id,
    required this.name,
    required this.title,
    required this.category,
    this.primaryCategoryId = 'plumber',
    this.categoryIds = const ['plumber'],
    this.profilePhotoUrl = '',
    this.profilePhotoPath = '',
    required this.rating,
    required this.trustScore,
    required this.matchScorePercent,
    required this.distanceKm,
    required this.hourlyRate,
    required this.isVerified,
    this.verificationStatus = 'verified',
    this.isAvailable = true,
    required this.skills,
    required this.bio,
    required this.completedJobs,
    this.latitude = 0.0,
    this.longitude = 0.0,
    this.serviceRadiusKm = 10.0,
    this.travelRatePerKm = 10.0,
    this.etaMinutes = 15,
  });

  /// Alias for backward compatibility
  String get avatarUrl => profilePhotoUrl;

  /// Worker is a PRO if average rating is 4.5 stars or higher
  bool get isPro => rating >= 4.5;

  factory WorkerProfile.fromJson(Map<String, dynamic> json) {
    final photo = json['profilePhotoUrl'] as String? ??
        json['profile_photo_url'] as String? ??
        json['photoUrl'] as String? ??
        json['avatar_url'] as String? ??
        json['avatarUrl'] as String? ??
        '';

    final primaryCat = json['primaryCategoryId'] as String? ??
        json['primary_category_id'] as String? ??
        json['primaryCategory'] as String? ??
        json['category'] as String? ??
        'plumber';

    List<String> cats = [];
    if (json['categoryIds'] is List) {
      cats = (json['categoryIds'] as List).map((e) => e.toString()).toList();
    } else if (json['category_ids'] is List) {
      cats = (json['category_ids'] as List).map((e) => e.toString()).toList();
    } else if (json['skills'] is List) {
      cats = (json['skills'] as List).map((e) => e.toString()).toList();
    }
    if (cats.isEmpty) {
      cats = [primaryCat];
    }

    final rawStatus = json['verificationStatus'] as String? ??
        json['verification_status'] as String? ??
        (json['is_verified'] == true || json['isVerified'] == true ? 'verified' : 'pending');

    final currentLocation = json['currentLocation'] as Map<String, dynamic>? ?? json['location'] as Map<String, dynamic>? ?? {};

    final lat = (currentLocation['latitude'] as num?)?.toDouble() ??
        (json['latitude'] as num?)?.toDouble() ??
        (json['lat'] as num?)?.toDouble() ??
        0.0;

    final lng = (currentLocation['longitude'] as num?)?.toDouble() ??
        (json['longitude'] as num?)?.toDouble() ??
        (json['lng'] as num?)?.toDouble() ??
        0.0;

    return WorkerProfile(
      id: json['id'] as String? ?? json['uid'] as String? ?? 'w_1',
      name: json['name'] as String? ?? json['fullName'] as String? ?? json['displayName'] as String? ?? 'Professional',
      title: json['title'] as String? ?? 'Specialist',
      category: json['category'] as String? ?? primaryCat,
      primaryCategoryId: primaryCat,
      categoryIds: cats,
      profilePhotoUrl: photo,
      profilePhotoPath: json['profilePhotoPath'] as String? ?? json['profile_photo_path'] as String? ?? '',
      rating: (json['rating'] as num?)?.toDouble() ?? 0.0,
      trustScore: (json['trust_score'] as num?)?.toInt() ?? json['trustScore'] as int? ?? 95,
      matchScorePercent: (json['match_score_percent'] as num?)?.toInt() ?? json['matchScorePercent'] as int? ?? 90,
      distanceKm: (json['distance_km'] as num?)?.toDouble() ?? (json['distanceKm'] as num?)?.toDouble() ?? 1.5,
      hourlyRate: (json['hourly_rate'] as num?)?.toDouble() ?? (json['hourlyRate'] as num?)?.toDouble() ?? 250.0,
      isVerified: rawStatus == 'verified' || json['is_verified'] == true || json['isVerified'] == true,
      verificationStatus: rawStatus,
      isAvailable: json['isAvailable'] as bool? ?? json['is_available'] as bool? ?? true,
      skills: (json['skills'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [],
      bio: json['bio'] as String? ?? 'Verified professional.',
      completedJobs: (json['completed_jobs'] as num?)?.toInt() ?? (json['completedJobsCount'] as num?)?.toInt() ?? 0,
      latitude: lat,
      longitude: lng,
      serviceRadiusKm: (json['serviceRadiusKm'] as num?)?.toDouble() ?? (json['service_radius_km'] as num?)?.toDouble() ?? 10.0,
      travelRatePerKm: (json['travelRatePerKm'] as num?)?.toDouble() ?? 10.0,
      etaMinutes: (json['etaMinutes'] as num?)?.toInt() ?? (json['eta_minutes'] as num?)?.toInt() ?? 15,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'uid': id,
      'name': name,
      'fullName': name,
      'title': title,
      'category': category,
      'primaryCategoryId': primaryCategoryId,
      'categoryIds': categoryIds,
      'profilePhotoUrl': profilePhotoUrl,
      'profilePhotoPath': profilePhotoPath,
      'rating': rating,
      'trustScore': trustScore,
      'matchScorePercent': matchScorePercent,
      'distanceKm': distanceKm,
      'hourlyRate': hourlyRate,
      'isVerified': isVerified,
      'verificationStatus': verificationStatus,
      'isAvailable': isAvailable,
      'skills': skills,
      'bio': bio,
      'completedJobs': completedJobs,
      'latitude': latitude,
      'longitude': longitude,
      'serviceRadiusKm': serviceRadiusKm,
      'travelRatePerKm': travelRatePerKm,
      'etaMinutes': etaMinutes,
      'currentLocation': {
        'latitude': latitude,
        'longitude': longitude,
      },
    };
  }
}

class ProblemAnalysisResult {
  final String issueTitle;
  final String problemSummary;
  final String category;
  final String urgency; // LOW, MEDIUM, HIGH, EMERGENCY
  final double priceMin;
  final double priceMax;
  final double estimatedDurationHours;
  final List<String> requiredSkills;

  const ProblemAnalysisResult({
    required this.issueTitle,
    required this.problemSummary,
    required this.category,
    required this.urgency,
    required this.priceMin,
    required this.priceMax,
    required this.estimatedDurationHours,
    required this.requiredSkills,
  });

  factory ProblemAnalysisResult.fromJson(Map<String, dynamic> json) {
    return ProblemAnalysisResult(
      issueTitle: json['issue_title'] as String? ?? 'Diagnosed Problem',
      problemSummary: json['problem_summary'] as String? ?? 'Problem description processed by AI.',
      category: json['category'] as String? ?? 'General Repair',
      urgency: json['urgency'] as String? ?? 'MEDIUM',
      priceMin: (json['price_min'] as num?)?.toDouble() ?? 40.0,
      priceMax: (json['price_max'] as num?)?.toDouble() ?? 85.0,
      estimatedDurationHours: (json['estimated_duration_hours'] as num?)?.toDouble() ?? 1.5,
      requiredSkills: (json['required_skills'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [],
    );
  }
}

class BookingJob {
  final String id;
  final String customerId;
  final String customerName;
  final String customerPhone;
  final String workerId;
  final String workerName;
  final String workerPhone;
  final String workerAvatar;
  final String workerTitle;
  final String category;
  final String serviceName;
  BookingStatus status;
  final String problemText;
  final double hourlyRateAtBooking;
  final double calculatedAmount;
  final double totalCost;
  final String address;
  final double customerLatitude;
  final double customerLongitude;
  final double workerLatitude;
  final double workerLongitude;
  final double distanceKm;
  final int etaMinutes;

  final DateTime? requestedAt;
  final DateTime? acceptedAt;
  final DateTime? rejectedAt;
  final DateTime? onTheWayAt;
  final DateTime? arrivedAt;
  final DateTime? serviceStartedAt;
  final DateTime? finishedAt;
  final DateTime? completedAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  final int serviceDurationSeconds;
  final int serviceDurationMinutes;
  final double serviceDurationHours;

  final String paymentMethod;
  final String paymentStatus;
  final bool isReviewed;
  final double reviewRating;
  final String reviewComment;

  BookingJob({
    required this.id,
    this.customerId = '',
    required this.customerName,
    this.customerPhone = '',
    required this.workerId,
    required this.workerName,
    this.workerPhone = '',
    this.workerAvatar = '',
    this.workerTitle = 'Professional',
    required this.category,
    this.serviceName = '',
    required this.status,
    this.problemText = '',
    this.hourlyRateAtBooking = 500.0,
    this.calculatedAmount = 0.0,
    required this.totalCost,
    required this.address,
    this.customerLatitude = 12.9352,
    this.customerLongitude = 77.6245,
    this.workerLatitude = 12.9380,
    this.workerLongitude = 77.6280,
    this.distanceKm = 1.5,
    this.etaMinutes = 12,
    this.requestedAt,
    this.acceptedAt,
    this.rejectedAt,
    this.onTheWayAt,
    this.arrivedAt,
    this.serviceStartedAt,
    this.finishedAt,
    this.completedAt,
    DateTime? createdAt,
    DateTime? updatedAt,
    this.serviceDurationSeconds = 0,
    this.serviceDurationMinutes = 0,
    this.serviceDurationHours = 0.0,
    this.paymentMethod = 'Pending',
    this.paymentStatus = 'pending',
    this.isReviewed = false,
    this.reviewRating = 0.0,
    this.reviewComment = '',
  })  : createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  factory BookingJob.fromFirestore(String docId, Map<String, dynamic> data) {
    DateTime? parseTs(dynamic val) {
      if (val == null) return null;
      if (val is DateTime) return val;
      if (val is int) return DateTime.fromMillisecondsSinceEpoch(val);
      try {
        if (val.runtimeType.toString().contains('Timestamp')) {
          return (val as dynamic).toDate() as DateTime;
        }
      } catch (_) {}
      return null;
    }

    final custLoc = data['customerServiceLocation'] as Map<String, dynamic>? ?? data['customerLocation'] as Map<String, dynamic>? ?? {};
    final workLoc = data['professionalLocation'] as Map<String, dynamic>? ?? data['workerLocation'] as Map<String, dynamic>? ?? {};

    final custLat = (custLoc['latitude'] as num?)?.toDouble() ?? (data['customerLatitude'] as num?)?.toDouble() ?? 12.9352;
    final custLng = (custLoc['longitude'] as num?)?.toDouble() ?? (data['customerLongitude'] as num?)?.toDouble() ?? 77.6245;

    final wrkLat = (workLoc['latitude'] as num?)?.toDouble() ?? (data['workerLatitude'] as num?)?.toDouble() ?? 12.9380;
    final wrkLng = (workLoc['longitude'] as num?)?.toDouble() ?? (data['workerLongitude'] as num?)?.toDouble() ?? 77.6280;

    final statusStr = data['status'] as String? ?? 'requested';

    final hourlyRate = (data['professionalHourlyRate'] as num?)?.toDouble() ??
        (data['hourlyRateAtBooking'] as num?)?.toDouble() ??
        (data['hourlyRate'] as num?)?.toDouble() ??
        (data['basePrice'] as num?)?.toDouble() ??
        500.0;

    final calcAmt = (data['calculatedAmount'] as num?)?.toDouble() ??
        (data['totalCost'] as num?)?.toDouble() ??
        0.0;

    return BookingJob(
      id: docId,
      customerId: data['customerId'] as String? ?? data['customerUid'] as String? ?? '',
      customerName: data['customerName'] as String? ?? 'Customer',
      customerPhone: data['customerPhone'] as String? ?? '',
      workerId: data['professionalId'] as String? ?? data['workerId'] as String? ?? '',
      workerName: data['professionalName'] as String? ?? data['workerName'] as String? ?? 'Professional',
      workerPhone: data['professionalPhone'] as String? ?? data['workerPhone'] as String? ?? '',
      workerAvatar: data['professionalPhotoUrl'] as String? ?? data['workerAvatar'] as String? ?? '',
      workerTitle: data['professionalTitle'] as String? ?? data['workerTitle'] as String? ?? 'Service Pro',
      category: data['serviceName'] as String? ?? data['category'] as String? ?? 'Household Service',
      serviceName: data['serviceName'] as String? ?? data['category'] as String? ?? 'Service',
      status: BookingStatusExtension.parse(statusStr),
      problemText: data['problemText'] as String? ?? data['problemSummary'] as String? ?? '',
      hourlyRateAtBooking: hourlyRate,
      calculatedAmount: calcAmt,
      totalCost: calcAmt > 0 ? calcAmt : hourlyRate,
      address: custLoc['address'] as String? ?? data['address'] as String? ?? 'Customer Location',
      customerLatitude: custLat,
      customerLongitude: custLng,
      workerLatitude: wrkLat,
      workerLongitude: wrkLng,
      distanceKm: (data['distanceKm'] as num?)?.toDouble() ?? 1.5,
      etaMinutes: (data['etaMinutes'] as num?)?.toInt() ?? 12,
      requestedAt: parseTs(data['requestedAt']),
      acceptedAt: parseTs(data['acceptedAt']),
      rejectedAt: parseTs(data['rejectedAt']),
      onTheWayAt: parseTs(data['onTheWayAt']),
      arrivedAt: parseTs(data['arrivedAt']),
      serviceStartedAt: parseTs(data['serviceStartedAt']),
      finishedAt: parseTs(data['finishedAt']),
      completedAt: parseTs(data['completedAt']),
      createdAt: parseTs(data['createdAt']) ?? DateTime.now(),
      updatedAt: parseTs(data['updatedAt']) ?? DateTime.now(),
      serviceDurationSeconds: (data['serviceDurationSeconds'] as num?)?.toInt() ?? 0,
      serviceDurationMinutes: (data['serviceDurationMinutes'] as num?)?.toInt() ?? 0,
      serviceDurationHours: (data['serviceDurationHours'] as num?)?.toDouble() ?? 0.0,
      paymentMethod: data['paymentMethod'] as String? ?? 'Pending',
      paymentStatus: data['paymentStatus'] as String? ?? 'pending',
      isReviewed: data['isReviewed'] as bool? ?? false,
      reviewRating: (data['reviewRating'] as num?)?.toDouble() ?? 0.0,
      reviewComment: data['reviewComment'] as String? ?? '',
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'bookingId': id,
      'customerId': customerId,
      'customerName': customerName,
      'customerPhone': customerPhone,
      'professionalId': workerId,
      'professionalName': workerName,
      'professionalPhone': workerPhone,
      'professionalPhotoUrl': workerAvatar,
      'professionalTitle': workerTitle,
      'serviceId': category,
      'serviceName': serviceName.isNotEmpty ? serviceName : category,
      'category': category,
      'status': status.value,
      'problemText': problemText,
      'professionalHourlyRate': hourlyRateAtBooking,
      'hourlyRateAtBooking': hourlyRateAtBooking,
      'calculatedAmount': calculatedAmount,
      'totalCost': calculatedAmount > 0 ? calculatedAmount : hourlyRateAtBooking,
      'customerServiceLocation': {
        'latitude': customerLatitude,
        'longitude': customerLongitude,
        'address': address,
      },
      'professionalLocation': {
        'latitude': workerLatitude,
        'longitude': workerLongitude,
      },
      'serviceDurationSeconds': serviceDurationSeconds,
      'serviceDurationMinutes': serviceDurationMinutes,
      'serviceDurationHours': serviceDurationHours,
      'distanceKm': distanceKm,
      'etaMinutes': etaMinutes,
      'paymentMethod': paymentMethod,
      'paymentStatus': paymentStatus,
      'isReviewed': isReviewed,
      'reviewRating': reviewRating,
      'reviewComment': reviewComment,
    };
  }
}
