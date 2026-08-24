import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../core/models/localpro_models.dart';
import '../../../core/constants/service_category_constants.dart';
import '../../../core/services/firebase_metrics_service.dart';
import '../../../core/services/session_persistence_service.dart';
import '../../../core/widgets/professional_avatar.dart';
import 'best_matches_screen.dart';

/// Dedicated Screen for "Find Pro" option.
/// Displays a search box and filters ONLY PRO Professionals (Rating >= 4.5)
/// based on trade search (e.g., Plumber -> Plumber PRO Professionals only).
class FindProScreen extends StatefulWidget {
  final String? initialCategory;
  final String? initialQuery;

  const FindProScreen({
    super.key,
    this.initialCategory,
    this.initialQuery,
  });

  @override
  State<FindProScreen> createState() => _FindProScreenState();
}

class _FindProScreenState extends State<FindProScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _selectedCategory = 'All';
  late final Stream<QuerySnapshot<Map<String, dynamic>>?> _workersStream;
  late final Future<List<Map<String, dynamic>>> _localWorkersFuture;

  final List<ServiceCategory> _allCategories = ServiceCategoryConstants.allCategories;

  @override
  void initState() {
    super.initState();
    if (widget.initialQuery != null && widget.initialQuery!.isNotEmpty) {
      _searchController.text = widget.initialQuery!;
      _searchQuery = widget.initialQuery!;
    }
    if (widget.initialCategory != null && widget.initialCategory!.isNotEmpty) {
      _selectedCategory = widget.initialCategory!;
    }

    _workersStream = FirebaseMetricsService().getRealtimeWorkersStream();
    _localWorkersFuture = SessionPersistenceService.instance.getRegisteredWorkersLocally();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        title: const Row(
          children: [
            Icon(Icons.star_rounded, color: Color(0xFF15803D), size: 24),
            SizedBox(width: 6),
            Text(
              'Find PRO Professionals',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Color(0xFF0F172A)),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          // Top Search & Filter Bar Section
          Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            color: Colors.white,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Search Input Box
                Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: TextField(
                    controller: _searchController,
                    onChanged: (val) {
                      setState(() {
                        _searchQuery = val.trim();
                      });
                    },
                    decoration: InputDecoration(
                      hintText: 'Search PRO Plumber, Electrician, AC Repair...',
                      hintStyle: const TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
                      prefixIcon: const Icon(Icons.search, color: Color(0xFF2563EB)),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear, size: 18, color: Color(0xFF64748B)),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _searchQuery = '');
                              },
                            )
                          : null,
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Category Filter Chips Carousel
                SizedBox(
                  height: 34,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: const Text('All PROs', style: TextStyle(fontSize: 12)),
                          selected: _selectedCategory == 'All',
                          selectedColor: const Color(0xFF16A34A),
                          labelStyle: TextStyle(
                            color: _selectedCategory == 'All' ? Colors.white : const Color(0xFF334155),
                            fontWeight: FontWeight.bold,
                          ),
                          onSelected: (sel) {
                            if (sel) setState(() => _selectedCategory = 'All');
                          },
                        ),
                      ),
                      ..._allCategories.map((cat) {
                        final isSel = _selectedCategory.toLowerCase() == cat.name.toLowerCase() ||
                            _selectedCategory.toLowerCase() == cat.id.toLowerCase();
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            avatar: Icon(cat.icon, size: 14, color: isSel ? Colors.white : const Color(0xFF2563EB)),
                            label: Text(cat.name, style: const TextStyle(fontSize: 12)),
                            selected: isSel,
                            selectedColor: const Color(0xFF16A34A),
                            labelStyle: TextStyle(
                              color: isSel ? Colors.white : const Color(0xFF334155),
                              fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
                            ),
                            onSelected: (sel) {
                              setState(() {
                                _selectedCategory = sel ? cat.name : 'All';
                              });
                            },
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // PRO Badge Info Header Banner
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            color: const Color(0xFFDCFCE7),
            child: Row(
              children: [
                const Icon(Icons.verified, color: Color(0xFF15803D), size: 16),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _searchQuery.isNotEmpty
                        ? 'Showing PRO Professionals (4.5★+) matching "$_searchQuery"'
                        : 'Showing verified PRO Professionals (4.5★+ Rating required)',
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF15803D)),
                  ),
                ),
              ],
            ),
          ),

          // PRO Workers Stream / Future List
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _localWorkersFuture,
              builder: (context, localWorkersSnap) {
                final localWorkers = localWorkersSnap.data ?? [];

                return StreamBuilder<QuerySnapshot<Map<String, dynamic>>?>(
                  stream: _workersStream,
                  builder: (context, snapshot) {
                    final firestoreDocs = snapshot.data?.docs;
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

                    final allProfiles = mergedMap.values.map((raw) => WorkerProfile.fromJson(raw)).toList();

                    // STRICT PRO FILTERING LOGIC:
                    // 1. Worker MUST be a PRO (rating >= 4.5)
                    // 2. Worker MUST match category / search query (e.g. plumber, electrician...)
                    final proList = allProfiles.where((w) {
                      // Requirement: Only PRO Professionals (rating >= 4.5) are shown
                      final isPro = w.rating >= 4.5;
                      if (!isPro) return false;

                      // Check category filter chip selection
                      if (_selectedCategory != 'All') {
                        final targetCatId = ServiceCategoryConstants.normalizeId(_selectedCategory);
                        final matchesCat = w.categoryIds.contains(targetCatId) ||
                            w.primaryCategoryId == targetCatId ||
                            ServiceCategoryConstants.normalizeId(w.category) == targetCatId;
                        if (!matchesCat) return false;
                      }

                      // Check text search query filter
                      if (_searchQuery.isNotEmpty) {
                        final q = _searchQuery.toLowerCase();
                        final matchesQuery = w.name.toLowerCase().contains(q) ||
                            w.title.toLowerCase().contains(q) ||
                            w.category.toLowerCase().contains(q) ||
                            w.bio.toLowerCase().contains(q) ||
                            w.skills.any((s) => s.toLowerCase().contains(q));
                        if (!matchesQuery) return false;
                      }

                      return true;
                    }).toList();

                    // Sort highest rated first
                    proList.sort((a, b) => b.rating.compareTo(a.rating));

                    if (snapshot.connectionState == ConnectionState.waiting && proList.isEmpty) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    if (proList.isEmpty) {
                      return Container(
                        padding: const EdgeInsets.all(24),
                        alignment: Alignment.center,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.search_off_rounded, size: 56, color: Color(0xFF94A3B8)),
                            const SizedBox(height: 12),
                            Text(
                              _searchQuery.isNotEmpty
                                  ? 'No PRO Professionals found for "$_searchQuery"'
                                  : 'No PRO Professionals in $_selectedCategory right now',
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF0F172A)),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Only professionals with 4.5+ star ratings are displayed here. Try searching another category like "Plumber", "Electrician", or clear filters.',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                            ),
                            const SizedBox(height: 16),
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF0B1953),
                                foregroundColor: Colors.white,
                              ),
                              icon: const Icon(Icons.refresh),
                              label: const Text('Clear Search & View All PROs'),
                              onPressed: () {
                                _searchController.clear();
                                setState(() {
                                  _searchQuery = '';
                                  _selectedCategory = 'All';
                                });
                              },
                            ),
                          ],
                        ),
                      );
                    }

                    return ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: proList.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 14),
                      itemBuilder: (context, index) {
                        final pro = proList[index];

                        return Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: const Color(0xFFBBF7D0), width: 1.5),
                            boxShadow: LocalProShadows.card,
                          ),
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
                                  const SizedBox(width: 12),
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
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 16,
                                                  color: Color(0xFF0F172A),
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                            // PRO Badge
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFFDCFCE7),
                                                borderRadius: BorderRadius.circular(20),
                                                border: Border.all(color: const Color(0xFF86EFAC)),
                                              ),
                                              child: const Row(
                                                children: [
                                                  Icon(Icons.star, size: 13, color: Color(0xFF15803D)),
                                                  SizedBox(width: 2),
                                                  Text(
                                                    'PRO ⚡',
                                                    style: TextStyle(
                                                      fontSize: 10,
                                                      fontWeight: FontWeight.bold,
                                                      color: Color(0xFF15803D),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                        Text(
                                          '${pro.category} • ${pro.title}',
                                          style: const TextStyle(fontSize: 13, color: Color(0xFF475569)),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),

                              // Details Badge Row
                              Row(
                                children: [
                                  // Star Rating Badge
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFEF3C7),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(Icons.star, size: 14, color: Colors.amber),
                                        const SizedBox(width: 4),
                                        Text(
                                          pro.rating.toStringAsFixed(1),
                                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF92400E)),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),

                                  // Completed Jobs Count Badge
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF1F5F9),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(Icons.check_circle_outline, size: 14, color: Color(0xFF2563EB)),
                                        const SizedBox(width: 4),
                                        Text(
                                          '${pro.completedJobs} jobs done',
                                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF1E3A8A)),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Spacer(),

                                  // Hourly Rate
                                  Text(
                                    '₹${pro.hourlyRate.toStringAsFixed(0)}/hr',
                                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF15803D)),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),

                              // Action Button
                              SizedBox(
                                width: double.infinity,
                                height: 42,
                                child: ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: LocalProColors.primary,
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                  ),
                                  onPressed: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => BestMatchesScreen(
                                          category: pro.category,
                                          categoryId: pro.primaryCategoryId,
                                        ),
                                      ),
                                    );
                                  },
                                  child: const Text('Book PRO Professional', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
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
        ],
      ),
    );
  }
}
