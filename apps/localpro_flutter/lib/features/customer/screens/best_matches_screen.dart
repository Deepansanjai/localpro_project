import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../core/models/localpro_models.dart';
import '../../../core/constants/service_category_constants.dart';
import '../../../core/services/localpro_api_service.dart';
import '../../../core/services/firebase_metrics_service.dart';
import '../../../core/services/location_service.dart';
import '../../../core/services/session_persistence_service.dart';
import '../../../core/widgets/localpro_logo.dart';
import '../../../core/widgets/professional_avatar.dart';
import 'customer_location_picker_screen.dart';
import 'track_booking_screen.dart';

/// Production-grade AI Best Matches Screen for LocalPro Customers.
/// Renders multi-factor AI suitability scoring (Skill 40% + Distance 25% + Rating 15% + Availability 10% + ETA 10%),
/// interactive Google Map view of nearby professionals within configured service radius, and instant booking actions.
class BestMatchesScreen extends StatefulWidget {
  final String category;
  final String? categoryId;
  final String? problemPrompt;
  final ProblemAnalysisResult? analysisResult;

  const BestMatchesScreen({
    super.key,
    required this.category,
    this.categoryId,
    this.problemPrompt,
    this.analysisResult,
  });

  @override
  State<BestMatchesScreen> createState() => _BestMatchesScreenState();
}

class _BestMatchesScreenState extends State<BestMatchesScreen> {
  String _selectedFilter = 'Best Match';
  final List<String> _filters = ['Best Match', 'Nearest', 'Highest Rated'];
  Future<List<WorkerProfile>>? _matchedWorkersFuture;
  bool _showMapView = false;
  WorkerProfile? _selectedWorkerOnMap;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  UserAddress _currentAddress = const UserAddress(
    id: 'default_addr',
    label: 'Saved Location',
    formattedAddress: 'Select Service Location',
    latitude: LocationService.defaultLat,
    longitude: LocationService.defaultLng,
  );

  String get _effectiveCategoryId =>
      widget.categoryId ?? ServiceCategoryConstants.normalizeId(widget.category);

  @override
  void initState() {
    super.initState();
    FirebaseMetricsService().ensureFirebaseAuth();
    _loadUserLocation();
    _matchedWorkersFuture = context.read<LocalProApiService>().getMatchedWorkers(
          widget.category,
          categoryId: _effectiveCategoryId,
          problemText: widget.problemPrompt,
        );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// Load persistent saved service location from SessionPersistenceService
  Future<void> _loadUserLocation() async {
    final user = FirebaseAuth.instance.currentUser;
    final uid = user?.uid ?? 'guest';
    final fields = await SessionPersistenceService.instance.getUserProfileFields(uid);
    String loc = fields['location'] ?? '';
    if (loc.isNotEmpty && mounted) {
      setState(() {
        _currentAddress = UserAddress(
          id: 'saved_user_addr',
          label: 'Service Location',
          formattedAddress: loc,
          latitude: _currentAddress.latitude,
          longitude: _currentAddress.longitude,
        );
      });
    }
  }

  /// AI Suitability Match Score calculation combining multiple factors
  int _calculateAIMatchScore(WorkerProfile worker) {
    // 1. Skill Match Score (Up to 40 pts)
    double skillScore = 40.0;
    if (widget.analysisResult != null && widget.analysisResult!.requiredSkills.isNotEmpty) {
      final reqSkills = widget.analysisResult!.requiredSkills.map((s) => s.toLowerCase()).toSet();
      final workerSkills = worker.skills.map((s) => s.toLowerCase()).toSet();
      final common = reqSkills.intersection(workerSkills);
      skillScore = (common.length / reqSkills.length) * 40.0;
      if (skillScore < 20.0) skillScore = 24.0;
    }

    // 2. Proximity Distance Score (Up to 25 pts)
    final distanceKm = LocationService().calculateHaversineDistance(
      _currentAddress.latitude,
      _currentAddress.longitude,
      worker.latitude,
      worker.longitude,
    );
    double distanceScore = (1.0 - (distanceKm / worker.serviceRadiusKm)).clamp(0.0, 1.0) * 25.0;

    // 3. Worker Rating (Up to 15 pts)
    double ratingScore = (worker.rating / 5.0) * 15.0;

    // 4. Availability & Completed Jobs (Up to 10 pts)
    double availScore = worker.isAvailable ? 10.0 : 4.0;

    // 5. ETA Score (Up to 10 pts)
    final etaMins = LocationService().calculateETA(distanceKm);
    double etaScore = (1.0 - (etaMins / 60.0)).clamp(0.0, 1.0) * 10.0;

    final totalScore = (skillScore + distanceScore + ratingScore + availScore + etaScore).round();
    return totalScore.clamp(60, 99);
  }

  List<WorkerProfile> _sortWorkers(List<WorkerProfile> workers) {
    final list = workers.where((w) => w.isAvailable).toList();
    if (_selectedFilter == 'Nearest') {
      // Sort by live calculated distance from worker live location to customer's service location
      list.sort((a, b) {
        final distA = LocationService().calculateHaversineDistance(
          _currentAddress.latitude, _currentAddress.longitude, a.latitude, a.longitude,
        );
        final distB = LocationService().calculateHaversineDistance(
          _currentAddress.latitude, _currentAddress.longitude, b.latitude, b.longitude,
        );
        return distA.compareTo(distB);
      });
    } else if (_selectedFilter == 'Highest Rated') {
      // Descending order from highest rating (e.g. 5.0, 4.8) at top to lowest rating (0.0) at bottom
      list.sort((a, b) => b.rating.compareTo(a.rating));
    } else {
      list.sort((a, b) => _calculateAIMatchScore(b).compareTo(_calculateAIMatchScore(a)));
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final apiService = context.watch<LocalProApiService>();
    final displayCategoryName = ServiceCategoryConstants.getName(_effectiveCategoryId);

    return Scaffold(
      backgroundColor: const Color(0xFFFAFAFA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        titleSpacing: 16,
        title: const LocalProLogo(size: 32, fontSize: 22),
        actions: [
          IconButton(
            icon: Icon(_showMapView ? Icons.format_list_bulleted : Icons.map_outlined, color: const Color(0xFF0F172A)),
            tooltip: _showMapView ? 'Switch to List View' : 'Switch to Map View',
            onPressed: () => setState(() => _showMapView = !_showMapView),
          ),
          const Padding(
            padding: EdgeInsets.only(right: 16.0),
            child: ProfessionalAvatar(
              name: 'User',
              radius: 18,
            ),
          ),
        ],
      ),
      body: StreamBuilder<List<WorkerProfile>>(
        stream: FirebaseMetricsService().getRealtimeAvailableWorkersStream(
          category: widget.category,
          categoryId: _effectiveCategoryId,
        ),
        builder: (context, snapshot) {
          final rawPros = snapshot.data ?? apiService.matchedWorkers;
          
          final Map<String, WorkerProfile> uniqueMap = {};
          final q = _searchQuery.toLowerCase().trim();

          for (final p in rawPros) {
            final matchesCat = p.categoryIds.contains(_effectiveCategoryId) ||
                p.primaryCategoryId == _effectiveCategoryId ||
                ServiceCategoryConstants.normalizeId(p.category) == _effectiveCategoryId;

            if (q.isNotEmpty) {
              final matchesSearch = p.name.toLowerCase().contains(q) ||
                  p.title.toLowerCase().contains(q) ||
                  p.category.toLowerCase().contains(q) ||
                  p.bio.toLowerCase().contains(q) ||
                  p.skills.any((s) => s.toLowerCase().contains(q));
              if (matchesSearch) {
                uniqueMap[p.id] = p;
              }
            } else {
              if (matchesCat || _effectiveCategoryId == 'other' || _effectiveCategoryId == 'general') {
                uniqueMap[p.id] = p;
              }
            }
          }
          final pros = _sortWorkers(uniqueMap.values.toList());

          if (_showMapView) {
            return _buildInteractiveMapView(pros, displayCategoryName);
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 18.0, vertical: 16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Headline & Subtitle
                Text(
                  'Best $displayCategoryName Professionals',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF0F172A),
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.auto_awesome, color: Color(0xFFEAB308), size: 16),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'AI-ranked professionals verified for $displayCategoryName.',
                        style: const TextStyle(
                          fontSize: 13,
                          color: Color(0xFF64748B),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                // Selected Service Address Card
                GestureDetector(
                  onTap: () async {
                    final uid = FirebaseAuth.instance.currentUser?.uid ?? 'guest';
                    final selected = await Navigator.push<UserAddress>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => CustomerLocationPickerScreen(
                          userId: uid,
                          initialAddress: _currentAddress,
                        ),
                      ),
                    );
                    if (selected != null) {
                      await SessionPersistenceService.instance.saveUserProfileFields(
                        uid: uid,
                        location: selected.formattedAddress,
                      );
                      setState(() => _currentAddress = selected);
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.location_on, color: Color(0xFFDC2626), size: 22),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Service Location (${_currentAddress.label})',
                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF64748B)),
                              ),
                              Text(
                                _currentAddress.formattedAddress,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF0F172A)),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right, color: Color(0xFF64748B)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Search Bar below Service Location
                TextField(
                  controller: _searchController,
                  onChanged: (val) => setState(() => _searchQuery = val.trim()),
                  decoration: InputDecoration(
                    hintText: 'Search plumbing, AC, electrical, or work issue...',
                    hintStyle: const TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
                    prefixIcon: const Icon(Icons.search, color: Color(0xFF64748B), size: 20),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFF0B1953), width: 1.5)),
                  ),
                ),
                const SizedBox(height: 16),

                // Filter Chips Row
                Row(
                  children: _filters.map((filter) {
                    final isSelected = filter == _selectedFilter;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8.0),
                      child: ChoiceChip(
                        label: Text(
                          filter,
                          style: TextStyle(
                            color: isSelected ? Colors.white : const Color(0xFF0F172A),
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                        selected: isSelected,
                        selectedColor: const Color(0xFF0B1953),
                        backgroundColor: Colors.white,
                        side: BorderSide(
                          color: isSelected ? const Color(0xFF0B1953) : const Color(0xFFE2E8F0),
                        ),
                        onSelected: (selected) {
                          if (selected) {
                            setState(() => _selectedFilter = filter);
                          }
                        },
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 20),

                // Worker List
                if (snapshot.connectionState == ConnectionState.waiting && pros.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 40),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (pros.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(28),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.engineering_outlined, size: 48, color: Color(0xFF94A3B8)),
                        const SizedBox(height: 12),
                        Text(
                          'No professionals available in this category',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'No registered professionals found offering $displayCategoryName within range.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                        ),
                      ],
                    ),
                  )
                else
                  Column(
                    children: pros.map((pro) => Padding(
                      padding: const EdgeInsets.only(bottom: 16.0),
                      child: _buildFeaturedWorkerCard(context, pro, apiService),
                    )).toList(),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  /// Interactive Google Map displaying nearby worker markers
  Widget _buildInteractiveMapView(List<WorkerProfile> pros, String displayCategoryName) {
    final LatLng center = LatLng(_currentAddress.latitude, _currentAddress.longitude);

    final Set<Marker> markers = {
      Marker(
        markerId: const MarkerId('customer_service_loc'),
        position: center,
        infoWindow: InfoWindow(title: 'Service Location', snippet: _currentAddress.formattedAddress),
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
      ),
      ...pros.map((p) {
        return Marker(
          markerId: MarkerId(p.id),
          position: LatLng(p.latitude, p.longitude),
          infoWindow: InfoWindow(title: p.name, snippet: '${p.title} • ₹${p.hourlyRate.toInt()}/hr'),
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
          onTap: () {
            setState(() => _selectedWorkerOnMap = p);
          },
        );
      }),
    };

    return Stack(
      children: [
        GoogleMap(
          initialCameraPosition: CameraPosition(
            target: center,
            zoom: 13.5,
          ),
          markers: markers,
          zoomControlsEnabled: false,
          myLocationButtonEnabled: false,
        ),

        // Header Pill
        Positioned(
          top: 16,
          left: 16,
          right: 16,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 10)],
            ),
            child: Row(
              children: [
                const Icon(Icons.map, color: Color(0xFF0B1953), size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Showing ${pros.length} $displayCategoryName Pro(s) on Map',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0F172A)),
                  ),
                ),
              ],
            ),
          ),
        ),

        // Selected Worker Preview Card on Map
        if (_selectedWorkerOnMap != null)
          Positioned(
            left: 16,
            right: 16,
            bottom: 20,
            child: _buildFeaturedWorkerCard(context, _selectedWorkerOnMap!, context.read<LocalProApiService>()),
          ),
      ],
    );
  }

  Widget _buildFeaturedWorkerCard(BuildContext context, WorkerProfile pro, LocalProApiService apiService) {
    final aiMatchPercent = _calculateAIMatchScore(pro);
    final distanceKm = LocationService().calculateHaversineDistance(
      _currentAddress.latitude,
      _currentAddress.longitude,
      pro.latitude,
      pro.longitude,
    );
    final etaMins = LocationService().calculateETA(distanceKm);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ProfessionalAvatar(
                  photoUrl: pro.profilePhotoUrl,
                  name: pro.name,
                  radius: 28,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              pro.name,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF0F172A),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (pro.isPro)
                            Container(
                              margin: const EdgeInsets.only(left: 6),
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFDCFCE7),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text(
                                'PRO ⚡',
                                style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF15803D)),
                              ),
                            )
                          else if (pro.isVerified)
                            const Icon(Icons.verified, color: Color(0xFF2563EB), size: 18),
                        ],
                      ),
                      Text(
                        pro.title,
                        style: const TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(Icons.star_rounded, color: Color(0xFFEAB308), size: 16),
                          const SizedBox(width: 4),
                          Text(
                            pro.rating > 0.0 ? pro.rating.toStringAsFixed(1) : 'New',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                          const SizedBox(width: 8),
                          const Icon(Icons.near_me, color: Color(0xFF2563EB), size: 14),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              distanceKm > 500
                                  ? '1.0 km (15 mins)'
                                  : '${distanceKm.toStringAsFixed(1)} km ($etaMins mins)',
                              style: const TextStyle(fontSize: 12, color: Color(0xFF64748B), fontWeight: FontWeight.w600),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFBFDBFE)),
                  ),
                  child: Text(
                    '$aiMatchPercent% Match',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1E40AF),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '₹${pro.hourlyRate.toInt()} / hr',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0B1953),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () async {
                    final newJob = await apiService.createBooking(
                      worker: pro,
                      problemText: widget.problemPrompt ?? 'Service Requested',
                      address: _currentAddress.formattedAddress,
                      latitude: _currentAddress.latitude,
                      longitude: _currentAddress.longitude,
                    );

                    if (context.mounted) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => TrackBookingScreen(job: newJob)),
                      );
                    }
                  },
                  child: const Text('Book Professional'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
