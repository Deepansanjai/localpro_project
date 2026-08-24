import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../core/constants/service_category_constants.dart';
import '../../../core/services/firebase_metrics_service.dart';
import '../../../core/services/session_persistence_service.dart';
import '../widgets/profile_photo_uploader_widget.dart';

class WorkerOnboardingWizard extends StatefulWidget {
  final VoidCallback? onCompleted;

  const WorkerOnboardingWizard({
    super.key,
    this.onCompleted,
  });

  @override
  State<WorkerOnboardingWizard> createState() => _WorkerOnboardingWizardState();
}

class _WorkerOnboardingWizardState extends State<WorkerOnboardingWizard> {
  int _currentStep = 0;
  bool _isSubmitting = false;

  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _ageController = TextEditingController();
  final _dobController = TextEditingController();
  final _jobTitleController = TextEditingController();
  final _dlNumberController = TextEditingController();
  final _aadhaarNumberController = TextEditingController();
  final _customHourlyRateController = TextEditingController(text: '1800');
  final _bioController = TextEditingController();

  String _selectedPrimaryCategoryId = ServiceCategoryConstants.plumber;
  final Set<String> _selectedAdditionalCategoryIds = {};
  String _uploadedPhotoUrl = '';

  final List<String> _hourlyRanges = [
    '₹0 - ₹100 / hr',
    '₹100 - ₹200 / hr',
    '₹200 - ₹300 / hr',
    '₹300 - ₹500 / hr',
    '₹500 - ₹800 / hr',
    '₹800 - ₹1500 / hr',
    '₹1500+ / hr (Specify Custom Amount)',
  ];
  String _selectedHourlyRange = '₹200 - ₹300 / hr';

  final List<String> _experienceLevels = [
    'Beginner (0-2 Yrs)',
    'Intermediate (2-5 Yrs)',
    'Expert (5-10 Yrs)',
    'Master (10+ Yrs)',
  ];
  String _selectedExperience = 'Intermediate (2-5 Yrs)';

  @override
  void initState() {
    super.initState();
    _loadInitialUserData();
  }

  Future<void> _loadInitialUserData() async {
    final currentUser = FirebaseAuth.instance.currentUser;
    final uid = currentUser?.uid ?? '';
    if (uid.isEmpty) return;

    final proProfile = await FirebaseMetricsService().getProfessionalProfile(uid);
    final localProgress = await SessionPersistenceService.instance.getOnboardingProgressLocally(uid);
    final fields = await SessionPersistenceService.instance.getUserProfileFields(uid);

    if (mounted) {
      setState(() {
        if (proProfile != null) {
          if (proProfile['name']?.toString().isNotEmpty == true) _nameController.text = proProfile['name'].toString();
          if (proProfile['fullName']?.toString().isNotEmpty == true && _nameController.text.isEmpty) _nameController.text = proProfile['fullName'].toString();
          if (proProfile['phone']?.toString().isNotEmpty == true) _phoneController.text = proProfile['phone'].toString();
          if (proProfile['age']?.toString().isNotEmpty == true) _ageController.text = proProfile['age'].toString();
          if (proProfile['dob']?.toString().isNotEmpty == true) _dobController.text = proProfile['dob'].toString();
          if (proProfile['dlNumber']?.toString().isNotEmpty == true) _dlNumberController.text = proProfile['dlNumber'].toString();
          if (proProfile['aadhaarNumber']?.toString().isNotEmpty == true) _aadhaarNumberController.text = proProfile['aadhaarNumber'].toString();
          if (proProfile['bio']?.toString().isNotEmpty == true) _bioController.text = proProfile['bio'].toString();
          if (proProfile['title']?.toString().isNotEmpty == true) _jobTitleController.text = proProfile['title'].toString();
          if (proProfile['photoUrl']?.toString().isNotEmpty == true) _uploadedPhotoUrl = proProfile['photoUrl'].toString();
          if (proProfile['primaryCategoryId']?.toString().isNotEmpty == true) {
            _selectedPrimaryCategoryId = ServiceCategoryConstants.normalizeId(proProfile['primaryCategoryId'].toString());
          }
          if (proProfile['categoryIds'] != null) {
            final cats = List<String>.from(proProfile['categoryIds']);
            _selectedAdditionalCategoryIds.addAll(cats.where((c) => c != _selectedPrimaryCategoryId));
          }
          if (proProfile['onboardingStep'] != null && proProfile['onboardingStep'] is int) {
            int savedStep = proProfile['onboardingStep'];
            if (savedStep >= 0 && savedStep <= 2) {
              _currentStep = savedStep;
            }
          }
        }

        if (_nameController.text.isEmpty && fields['name']?.isNotEmpty == true) _nameController.text = fields['name']!;
        if (_phoneController.text.isEmpty && fields['phone']?.isNotEmpty == true) _phoneController.text = fields['phone']!;

        if (proProfile == null && localProgress['step'] is int) {
          int lStep = localProgress['step'];
          if (lStep >= 0 && lStep <= 2) _currentStep = lStep;
        }

        final catName = ServiceCategoryConstants.getName(_selectedPrimaryCategoryId);
        if (_jobTitleController.text.isEmpty) {
          _jobTitleController.text = 'Master $catName Specialist';
        }
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _jobTitleController.dispose();
    _dlNumberController.dispose();
    _aadhaarNumberController.dispose();
    _customHourlyRateController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  double _getCalculatedHourlyRate() {
    if (_selectedHourlyRange.contains('0 - 100')) return 80.0;
    if (_selectedHourlyRange.contains('100 - 200')) return 150.0;
    if (_selectedHourlyRange.contains('200 - 300')) return 250.0;
    if (_selectedHourlyRange.contains('300 - 500')) return 400.0;
    if (_selectedHourlyRange.contains('500 - 800')) return 650.0;
    if (_selectedHourlyRange.contains('800 - 1500')) return 1100.0;
    if (_selectedHourlyRange.contains('1500+')) {
      return double.tryParse(_customHourlyRateController.text.trim()) ?? 1800.0;
    }
    return 250.0;
  }

  Future<void> _submitProfessionalRegistration() async {
    final name = _nameController.text.trim();
    final phone = _phoneController.text.trim();
    final dlNumber = _dlNumberController.text.trim();
    final aadhaarNumber = _aadhaarNumberController.text.trim();

    if (name.isEmpty || phone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter your Full Name and Mobile Phone Number.')),
      );
      return;
    }

    if (dlNumber.isEmpty && aadhaarNumber.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter either your Driving License (DL) or Aadhaar Number for verification.')),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    final currentUser = FirebaseAuth.instance.currentUser;
    final uid = currentUser?.uid ?? 'w_${phone.replaceAll(RegExp(r'\D'), '')}';
    final email = currentUser?.email ?? '$phone@localpro.app';
    final rate = _getCalculatedHourlyRate();
    final rateRangeText = _selectedHourlyRange.contains('1500+')
        ? 'Custom (₹${_customHourlyRateController.text.trim()}/hr)'
        : _selectedHourlyRange;
    final bioText = _bioController.text.trim();

    final allCategoryIds = {_selectedPrimaryCategoryId, ..._selectedAdditionalCategoryIds}.toList();
    final primaryCatName = ServiceCategoryConstants.getName(_selectedPrimaryCategoryId);

    await FirebaseMetricsService().registerProfessionalWorker(
      uid: uid,
      name: name,
      phone: phone,
      email: email,
      category: primaryCatName,
      age: _ageController.text.trim(),
      dob: _dobController.text.trim(),
      primaryCategoryId: _selectedPrimaryCategoryId,
      categoryIds: allCategoryIds,
      title: _jobTitleController.text.trim().isEmpty ? 'Certified $primaryCatName Specialist' : _jobTitleController.text.trim(),
      hourlyRate: rate,
      hourlyRateRange: rateRangeText,
      experience: _selectedExperience,
      dlNumber: dlNumber,
      aadhaarNumber: aadhaarNumber,
      photoUrl: _uploadedPhotoUrl,
      bio: bioText.isEmpty ? 'Verified professional offering $primaryCatName services.' : bioText,
      verificationStatus: 'verified',
    );

    if (mounted) {
      setState(() => _isSubmitting = false);

      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: const Row(
            children: [
              Icon(Icons.verified, color: Color(0xFF059669), size: 28),
              SizedBox(width: 8),
              Expanded(child: Text('Account Activated!', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18))),
            ],
          ),
          content: Text(
            'Your professional profile has been activated and mapped to $primaryCatName (and ${allCategoryIds.length - 1} secondary skill categories). You can now receive customer requests for these services.',
            style: const TextStyle(fontSize: 13, color: Color(0xFF334155)),
          ),
          actions: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF059669),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () {
                Navigator.pop(ctx);
                if (widget.onCompleted != null) {
                  widget.onCompleted!();
                } else if (Navigator.canPop(context)) {
                  Navigator.pop(context);
                }
              },
              child: const Text('Go to Worker Dashboard', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = FirebaseAuth.instance.currentUser;
    final effectiveUid = currentUser?.uid ?? 'w_${_phoneController.text.replaceAll(RegExp(r'\D'), '')}';

    return Scaffold(
      backgroundColor: const Color(0xFFFAFAFA),
      appBar: AppBar(
        title: const Text('Professional Account Activation', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF0F172A),
        elevation: 0,
      ),
      body: Stepper(
        currentStep: _currentStep,
        onStepContinue: () async {
          if (_currentStep < 2) {
            final nextStep = _currentStep + 1;
            setState(() => _currentStep = nextStep);
            await FirebaseMetricsService().saveOnboardingProgress(
              uid: effectiveUid,
              step: nextStep,
              draftData: {
                'name': _nameController.text.trim(),
                'phone': _phoneController.text.trim(),
                'primaryCategoryId': _selectedPrimaryCategoryId,
                'categoryIds': {_selectedPrimaryCategoryId, ..._selectedAdditionalCategoryIds}.toList(),
                'dlNumber': _dlNumberController.text.trim(),
                'aadhaarNumber': _aadhaarNumberController.text.trim(),
                'experience': _selectedExperience,
                'hourlyRateRange': _selectedHourlyRange,
                'bio': _bioController.text.trim(),
                'verificationStatus': 'in_progress',
              },
            );
          } else {
            _submitProfessionalRegistration();
          }
        },
        onStepCancel: () {
          if (_currentStep > 0) {
            setState(() => _currentStep -= 1);
          }
        },
        controlsBuilder: (context, details) {
          return Padding(
            padding: const EdgeInsets.only(top: 20.0),
            child: Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0B1953),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: _isSubmitting ? null : details.onStepContinue,
                    child: _isSubmitting
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              _currentStep == 2 ? 'Submit Professional Account' : 'Continue',
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                  ),
                ),
                if (_currentStep > 0) ...[
                  const SizedBox(width: 12),
                  TextButton(
                    onPressed: details.onStepCancel,
                    child: const Text('Back', style: TextStyle(color: Color(0xFF64748B))),
                  ),
                ],
              ],
            ),
          );
        },
        steps: [
          // STEP 1: PERSONAL & PRE-FILLED INFO
          Step(
            title: const Text('Personal Info & Pre-filled Job', style: TextStyle(fontWeight: FontWeight.bold)),
            subtitle: const Text('Name, Phone & Pre-entered Primary Job'),
            isActive: _currentStep >= 0,
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Full Name *', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF334155))),
                const SizedBox(height: 4),
                TextField(
                  controller: _nameController,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.person_outline, size: 18),
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                const SizedBox(height: 12),

                const Text('Mobile Phone Number *', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF334155))),
                const SizedBox(height: 4),
                TextField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.phone_outlined, size: 18),
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                const SizedBox(height: 12),

                // Primary Job Preview Banner
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFBFDBFE)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.check_circle_outline, color: Color(0xFF1D4ED8), size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Primary Category: ${ServiceCategoryConstants.getName(_selectedPrimaryCategoryId)}',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF1E40AF)),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // STEP 2: CONTROLLED CATEGORIES & MULTI-SKILLS
          Step(
            title: const Text('Job Categories, Rate & Experience', style: TextStyle(fontWeight: FontWeight.bold)),
            subtitle: const Text('Primary & Additional Services, Hourly Rate, Experience'),
            isActive: _currentStep >= 1,
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Primary Job Category Dropdown
                const Text('Primary Service Category *', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF334155))),
                const SizedBox(height: 4),
                DropdownButtonFormField<String>(
                  initialValue: _selectedPrimaryCategoryId,
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  items: ServiceCategoryConstants.allCategories.map((cat) {
                    return DropdownMenuItem(
                      value: cat.id,
                      child: Row(
                        children: [
                          Icon(cat.icon, size: 18, color: const Color(0xFF0B1953)),
                          const SizedBox(width: 8),
                          Text(cat.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                        ],
                      ),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setState(() {
                        _selectedPrimaryCategoryId = val;
                        _jobTitleController.text = 'Master ${ServiceCategoryConstants.getName(val)} Specialist';
                      });
                    }
                  },
                ),
                const SizedBox(height: 14),

                // Multi-skills: Additional Secondary Categories
                const Text('Additional Secondary Service Skills (Optional)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF334155))),
                const SizedBox(height: 2),
                const Text(
                  'Select additional categories where you provide verified services. You will only appear in searches for selected categories.',
                  style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                ),
                const SizedBox(height: 8),

                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: ServiceCategoryConstants.allCategories
                      .where((cat) => cat.id != _selectedPrimaryCategoryId && cat.id != ServiceCategoryConstants.other)
                      .map((cat) {
                    final isSelected = _selectedAdditionalCategoryIds.contains(cat.id);
                    return FilterChip(
                      selected: isSelected,
                      avatar: Icon(cat.icon, size: 16, color: isSelected ? Colors.white : const Color(0xFF0B1953)),
                      label: Text(cat.name, style: TextStyle(fontSize: 12, fontWeight: isSelected ? FontWeight.bold : FontWeight.w500)),
                      selectedColor: const Color(0xFF0B1953),
                      backgroundColor: Colors.white,
                      labelStyle: TextStyle(color: isSelected ? Colors.white : const Color(0xFF0F172A)),
                      checkmarkColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                        side: BorderSide(color: isSelected ? const Color(0xFF0B1953) : const Color(0xFFCBD5E1)),
                      ),
                      onSelected: (selected) {
                        setState(() {
                          if (selected) {
                            _selectedAdditionalCategoryIds.add(cat.id);
                          } else {
                            _selectedAdditionalCategoryIds.remove(cat.id);
                          }
                        });
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),

                // Hourly Rate Tier Selector
                const Text('Hourly Rate Range *', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF334155))),
                const SizedBox(height: 4),
                DropdownButtonFormField<String>(
                  initialValue: _selectedHourlyRange,
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  items: _hourlyRanges.map((range) {
                    return DropdownMenuItem(value: range, child: Text(range, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)));
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _selectedHourlyRange = val);
                  },
                ),
                const SizedBox(height: 8),

                if (_selectedHourlyRange.contains('1500+')) ...[
                  const Text('Enter Specified Custom Hourly Rate (₹)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF15803D))),
                  const SizedBox(height: 4),
                  TextField(
                    controller: _customHourlyRateController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      hintText: 'e.g. 1800',
                      prefixIcon: const Icon(Icons.currency_rupee, size: 18, color: Color(0xFF15803D)),
                      filled: true,
                      fillColor: const Color(0xFFF0FDF4),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFF86EFAC))),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],

                // Experience Level
                const Text('Years of Experience *', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF334155))),
                const SizedBox(height: 4),
                DropdownButtonFormField<String>(
                  initialValue: _selectedExperience,
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  items: _experienceLevels.map((exp) {
                    return DropdownMenuItem(value: exp, child: Text(exp, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)));
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _selectedExperience = val);
                  },
                ),
                const SizedBox(height: 12),

                // Bio
                const Text('Experience Description & Bio', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF334155))),
                const SizedBox(height: 4),
                TextField(
                  controller: _bioController,
                  maxLines: 2,
                  decoration: InputDecoration(
                    hintText: 'e.g. 5+ years specialist offering pipe repairs and electrical maintenance',
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ],
            ),
          ),

          // STEP 3: REAL PHOTO UPLOAD & VERIFICATION
          Step(
            title: const Text('Real Photo & ID Verification', style: TextStyle(fontWeight: FontWeight.bold)),
            subtitle: const Text('Selfie/Photo Upload, Driving License & Aadhaar Number'),
            isActive: _currentStep >= 2,
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Real Profile Photo Uploader Component
                ProfilePhotoUploaderWidget(
                  initialPhotoUrl: _uploadedPhotoUrl,
                  professionalName: _nameController.text.trim().isNotEmpty ? _nameController.text.trim() : 'Professional',
                  uid: effectiveUid,
                  onPhotoChanged: (url) {
                    setState(() => _uploadedPhotoUrl = url);
                  },
                ),
                const SizedBox(height: 16),

                // DL Number
                const Text('Driving License (DL) Number *', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF334155))),
                const SizedBox(height: 4),
                TextField(
                  controller: _dlNumberController,
                  decoration: InputDecoration(
                    hintText: 'DL-1420110012345',
                    prefixIcon: const Icon(Icons.badge_outlined, size: 18),
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                const SizedBox(height: 12),

                // Aadhaar Number
                const Text('Aadhaar Card Number *', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF334155))),
                const SizedBox(height: 4),
                TextField(
                  controller: _aadhaarNumberController,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    hintText: '1234 5678 9012',
                    prefixIcon: const Icon(Icons.credit_card_outlined, size: 18),
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                const SizedBox(height: 14),

                // Activation Disclaimer Card
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0FDF4),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFF86EFAC)),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.verified, color: Color(0xFF15803D), size: 18),
                          SizedBox(width: 6),
                          Text('Real Profile & Anti-Fake Certification', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF166534))),
                        ],
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Upon clicking Submit, your profile will be registered with your genuine uploaded photo and categorized strictly under your selected services.',
                        style: TextStyle(fontSize: 11, color: Color(0xFF15803D), height: 1.3),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
