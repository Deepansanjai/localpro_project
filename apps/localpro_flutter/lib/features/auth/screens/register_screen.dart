import 'package:flutter/material.dart';
import '../../../core/widgets/localpro_logo.dart';
import '../../../core/services/firebase_metrics_service.dart';
import '../../../core/services/otp_auth_service.dart';
import 'login_screen.dart';

class RegisterScreen extends StatefulWidget {
  final UserRole initialRole;
  final Function(UserRole role) onRegisterSuccess;
  final VoidCallback onGoToLogin;
  final VoidCallback? onBackToRoleSelection;

  const RegisterScreen({
    super.key,
    this.initialRole = UserRole.customer,
    required this.onRegisterSuccess,
    required this.onGoToLogin,
    this.onBackToRoleSelection,
  });

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  late UserRole _selectedRole;

  // Step Counter: 1 = Personal Details (Name, Age, DOB), 2 = Contact Info & Duplicate Check, 3 = Dual Verification (Mobile + Email)
  int _currentStep = 1;

  // Step 1 Controllers: Personal Details & Professional Job Info
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _ageController = TextEditingController();
  final TextEditingController _dobController = TextEditingController();
  final TextEditingController _jobNameController = TextEditingController();

  String _selectedCategory = 'Plumbing';
  final List<String> _categories = [
    'Plumbing',
    'Electrical',
    'AC Repair',
    'Cleaning',
    'Carpentry',
    'Painting',
    'Appliance',
  ];

  // Step 2 Controllers: Contact Info
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();

  // Step 3 Controllers: Verification OTPs
  final TextEditingController _mobileOtpController = TextEditingController();
  final TextEditingController _emailOtpController = TextEditingController();

  // Verification Flags & State
  bool _isMobileOtpSent = false;
  bool _isMobileVerified = false;
  String? _mobileOtpNotice;

  bool _isEmailOtpSent = false;
  bool _isEmailVerified = false;
  String? _emailOtpNotice;

  bool _isLoading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _selectedRole = widget.initialRole;
    _jobNameController.text = 'Master Plumbing Specialist';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _ageController.dispose();
    _dobController.dispose();
    _jobNameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _mobileOtpController.dispose();
    _emailOtpController.dispose();
    super.dispose();
  }

  void _showErrorDialog(String title, String message) {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: Color(0xFFDC2626), size: 24),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17, color: Color(0xFF0F172A)),
              ),
            ),
          ],
        ),
        content: Text(
          message,
          style: const TextStyle(fontSize: 14, color: Color(0xFF334155), height: 1.4),
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0B1953),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  // Pick Date of Birth
  Future<void> _selectDob(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now().subtract(const Duration(days: 365 * 20)),
      firstDate: DateTime(1930),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Color(0xFF0B1953),
              onPrimary: Colors.white,
              onSurface: Color(0xFF0F172A),
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      final formatted = "${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}";
      _dobController.text = formatted;

      // Auto compute age if not set
      final today = DateTime.now();
      int calculatedAge = today.year - picked.year;
      if (today.month < picked.month || (today.month == picked.month && today.day < picked.day)) {
        calculatedAge--;
      }
      if (calculatedAge > 0 && _ageController.text.isEmpty) {
        _ageController.text = calculatedAge.toString();
      }
    }
  }

  // STEP 1 Submission: Validate Personal Info & Job Specification
  void _handleStep1Next() {
    final name = _nameController.text.trim();
    final age = _ageController.text.trim();
    final dob = _dobController.text.trim();
    final jobName = _jobNameController.text.trim();
    final isProfessional = _selectedRole == UserRole.professional;

    if (name.isEmpty || age.isEmpty || dob.isEmpty || (isProfessional && jobName.isEmpty)) {
      setState(() => _errorMessage = isProfessional
          ? 'Please enter your Full Name, Age, Date of Birth, and Job Name / Profession.'
          : 'Please enter your Full Name, Age, and Date of Birth.');
      return;
    }

    final parsedAge = int.tryParse(age);
    if (parsedAge == null || parsedAge <= 0 || parsedAge > 120) {
      setState(() => _errorMessage = 'Please enter a valid age.');
      return;
    }

    setState(() {
      _errorMessage = null;
      _currentStep = 2; // Move to Step 2: Contact Details & Anti-Fake Check
    });
  }

  // STEP 2 Submission: Contact Info & Anti-Fake User Uniqueness Database Check
  Future<void> _handleStep2CheckAndNext() async {
    final phone = _phoneController.text.trim();
    final email = _emailController.text.trim().toLowerCase();

    if (phone.isEmpty || phone.length < 7) {
      setState(() => _errorMessage = 'Please enter a valid mobile phone number.');
      return;
    }

    if (email.isEmpty || !email.contains('@')) {
      setState(() => _errorMessage = 'Please enter a valid email address.');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    // Check Database for duplicate user records (Anti-Fake Users Check)
    final checkRes = await OtpAuthService().checkAccountUniqueness(email: email, phone: phone);
    if (!mounted) return;

    setState(() => _isLoading = false);

    if (checkRes['exists'] == true) {
      _showErrorDialog('Duplicate User Detected', checkRes['message'] as String? ?? 'An account already exists.');
      return;
    }

    // Both email & phone are unique! Move to Step 3 (Dual Verification)
    setState(() {
      _currentStep = 3;
      _errorMessage = null;
    });
  }

  // STEP 3: Send Mobile SMS OTP
  Future<void> _handleSendMobileOtp() async {
    final phone = _phoneController.text.trim();
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final res = await OtpAuthService().sendOtp(phone);
    if (!mounted) return;

    setState(() => _isLoading = false);

    if (res['success'] == true) {
      final code = res['otp'] as String;
      setState(() {
        _isMobileOtpSent = true;
        _mobileOtpNotice = 'SMS OTP sent by database! Verification Code: $code';
      });
    } else {
      setState(() => _errorMessage = res['message'] as String? ?? 'Failed to send Mobile OTP.');
    }
  }

  // STEP 3: Verify Mobile SMS OTP
  Future<void> _handleVerifyMobileOtp() async {
    final phone = _phoneController.text.trim();
    final otp = _mobileOtpController.text.trim();

    if (otp.isEmpty) {
      setState(() => _errorMessage = 'Please enter the Mobile OTP code.');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final res = await OtpAuthService().verifyOtp(phone, otp);
    if (!mounted) return;

    setState(() => _isLoading = false);

    if (res['success'] == true) {
      setState(() {
        _isMobileVerified = true;
        _mobileOtpNotice = 'Mobile Number Verified Successfully!';
      });
    } else {
      setState(() {
        _errorMessage = 'Mobile OTP does not match! Please check your code or verify via Email.';
      });
    }
  }

  // STEP 3: Send Email Verification OTP
  Future<void> _handleSendEmailOtp() async {
    final email = _emailController.text.trim();
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final res = await OtpAuthService().sendEmailOtp(email);
    if (!mounted) return;

    setState(() => _isLoading = false);

    if (res['success'] == true) {
      final code = res['otp'] as String;
      setState(() {
        _isEmailOtpSent = true;
        _emailOtpNotice = 'Verification email sent by database! Code: $code';
      });
    } else {
      setState(() => _errorMessage = res['message'] as String? ?? 'Failed to send Email OTP.');
    }
  }

  // STEP 3: Verify Email OTP
  Future<void> _handleVerifyEmailOtp() async {
    final email = _emailController.text.trim();
    final otp = _emailOtpController.text.trim();

    if (otp.isEmpty) {
      setState(() => _errorMessage = 'Please enter the Email OTP code.');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final res = await OtpAuthService().verifyEmailOtp(email, otp);
    if (!mounted) return;

    setState(() => _isLoading = false);

    if (res['success'] == true) {
      setState(() {
        _isEmailVerified = true;
        _emailOtpNotice = 'Email Address Verified Successfully!';
      });
    } else {
      setState(() {
        _errorMessage = 'Email OTP does not match! Please check the verification code sent to your email.';
      });
    }
  }

  // Final Account Creation (Only when BOTH Mobile & Email are verified)
  Future<void> _handleFinalAccountCreation() async {
    if (!_isMobileVerified || !_isEmailVerified) {
      _showErrorDialog(
        'Dual Verification Required',
        'Both your Mobile Number AND Email Address must be verified before account creation.',
      );
      return;
    }

    final name = _nameController.text.trim();
    final age = _ageController.text.trim();
    final dob = _dobController.text.trim();
    final email = _emailController.text.trim();
    final phone = _phoneController.text.trim();
    final isProfessional = _selectedRole == UserRole.professional;
    final roleName = isProfessional ? 'worker' : 'customer';
    final jobName = _jobNameController.text.trim();
    final category = _selectedCategory;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final res = await OtpAuthService().createPasswordlessAccount(
      name: name,
      age: age,
      dob: dob,
      email: email,
      phone: phone,
      role: roleName,
      category: isProfessional ? category : null,
      jobName: isProfessional ? jobName : null,
    );
    if (!mounted) return;

    final uid = res['uid'] as String? ?? 'usr_${email.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_')}';

    await FirebaseMetricsService().recordUserLogin(
      email: email,
      role: roleName,
      name: name,
      age: age,
      dob: dob,
      phone: phone,
      userId: uid,
      loginType: 'passwordless_registration',
    );

    await FirebaseMetricsService().updateUserProfile(
      uid: uid,
      name: name,
      age: age,
      dob: dob,
      phone: phone,
    );

    if (isProfessional) {
      await FirebaseMetricsService().registerProfessionalWorker(
        uid: uid,
        name: name,
        phone: phone,
        email: email,
        category: category,
        title: jobName.isEmpty ? 'Certified $category Specialist' : jobName,
      );
    }

    if (mounted) {
      setState(() => _isLoading = false);
      widget.onRegisterSuccess(_selectedRole);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isCustomer = _selectedRole == UserRole.customer;

    return Scaffold(
      backgroundColor: const Color(0xFFFAFAFA),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF0F172A)),
          onPressed: _currentStep > 1
              ? () => setState(() => _currentStep--)
              : (widget.onBackToRoleSelection ?? widget.onGoToLogin),
          tooltip: 'Back',
        ),
        title: Text(
          _currentStep > 1 ? 'Step $_currentStep of 3' : 'Back to Login',
          style: const TextStyle(fontSize: 14, color: Color(0xFF64748B), fontWeight: FontWeight.w600),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
            child: Container(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Logo Header
                  const Center(
                    child: LocalProLogo(size: 36, fontSize: 26),
                  ),
                  const SizedBox(height: 14),

                  // Dedicated Portal Badge & Registration Header
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        color: isCustomer ? const Color(0xFFEFF6FF) : const Color(0xFFEEF2FF),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: isCustomer ? const Color(0xFFBFDBFE) : const Color(0xFFC7D2FE)),
                      ),
                      child: Text(
                        isCustomer ? 'PASSWORDLESS CUSTOMER REGISTRATION' : 'PASSWORDLESS WORKER REGISTRATION',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: isCustomer ? const Color(0xFF1D4ED8) : const Color(0xFF4338CA),
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  Text(
                    _currentStep == 1
                        ? 'Personal Information'
                        : _currentStep == 2
                            ? 'Contact & Database Check'
                            : 'Dual Verification',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _currentStep == 1
                        ? 'Step 1: Provide your Name, Age & Date of Birth'
                        : _currentStep == 2
                            ? 'Step 2: Enter unique Mobile & Email address'
                            : 'Step 3: Verify Mobile SMS OTP & Email Verification OTP',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF64748B),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Progress Step Indicator Bar
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          height: 4,
                          decoration: BoxDecoration(
                            color: const Color(0xFF0B1953),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Container(
                          height: 4,
                          decoration: BoxDecoration(
                            color: _currentStep >= 2 ? const Color(0xFF0B1953) : const Color(0xFFE2E8F0),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Container(
                          height: 4,
                          decoration: BoxDecoration(
                            color: _currentStep >= 3 ? const Color(0xFF0B1953) : const Color(0xFFE2E8F0),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Form Container Card
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFFF1F5F9)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.03),
                          blurRadius: 16,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_errorMessage != null) ...[
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF2F2),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: const Color(0xFFFCA5A5)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.warning_amber_rounded, color: Color(0xFFDC2626), size: 20),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _errorMessage!,
                                    style: const TextStyle(color: Color(0xFFDC2626), fontSize: 13, fontWeight: FontWeight.w500),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],

                        // STEP 1: PERSONAL INFORMATION (Name, Age, DOB)
                        if (_currentStep == 1) ...[
                          const Text(
                            'Full Name',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF334155)),
                          ),
                          const SizedBox(height: 6),
                          TextField(
                            controller: _nameController,
                            decoration: InputDecoration(
                              hintText: 'John Doe',
                              prefixIcon: const Icon(Icons.person_outline, size: 19, color: Color(0xFF64748B)),
                              filled: true,
                              fillColor: const Color(0xFFF8FAFC),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(color: Color(0xFF0B1953), width: 1.5),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),

                          Row(
                            children: [
                              Expanded(
                                flex: 2,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Age',
                                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF334155)),
                                    ),
                                    const SizedBox(height: 6),
                                    TextField(
                                      controller: _ageController,
                                      keyboardType: TextInputType.number,
                                      decoration: InputDecoration(
                                        hintText: '25',
                                        prefixIcon: const Icon(Icons.cake_outlined, size: 19, color: Color(0xFF64748B)),
                                        filled: true,
                                        fillColor: const Color(0xFFF8FAFC),
                                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                                        enabledBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(12),
                                          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                                        ),
                                        focusedBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(12),
                                          borderSide: const BorderSide(color: Color(0xFF0B1953), width: 1.5),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                flex: 3,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Date of Birth (DOB)',
                                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF334155)),
                                    ),
                                    const SizedBox(height: 6),
                                    TextField(
                                      controller: _dobController,
                                      readOnly: true,
                                      onTap: () => _selectDob(context),
                                      decoration: InputDecoration(
                                        hintText: 'YYYY-MM-DD',
                                        prefixIcon: const Icon(Icons.calendar_today_outlined, size: 18, color: Color(0xFF64748B)),
                                        filled: true,
                                        fillColor: const Color(0xFFF8FAFC),
                                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                                        enabledBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(12),
                                          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                                        ),
                                        focusedBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(12),
                                          borderSide: const BorderSide(color: Color(0xFF0B1953), width: 1.5),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),

                          // PROFESSIONAL JOB NAME & SPECIFICATION (Only for Professional Account Creation)
                          if (_selectedRole == UserRole.professional) ...[
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF0FDF4),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: const Color(0xFFBBF7D0)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Row(
                                    children: [
                                      Icon(Icons.work_outline, color: Color(0xFF15803D), size: 18),
                                      SizedBox(width: 6),
                                      Text(
                                        'Professional Trade & Job Specification',
                                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF166534)),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),

                                  const Text(
                                    'Trade Category',
                                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF334155)),
                                  ),
                                  const SizedBox(height: 4),
                                  DropdownButtonFormField<String>(
                                    initialValue: _selectedCategory,
                                    decoration: InputDecoration(
                                      filled: true,
                                      fillColor: Colors.white,
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
                                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFF15803D), width: 1.5)),
                                    ),
                                    items: _categories.map((cat) {
                                      return DropdownMenuItem(
                                        value: cat,
                                        child: Text(cat, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                                      );
                                    }).toList(),
                                    onChanged: (val) {
                                      if (val != null) {
                                        setState(() {
                                          _selectedCategory = val;
                                          _jobNameController.text = 'Master $val Specialist';
                                        });
                                      }
                                    },
                                  ),
                                  const SizedBox(height: 10),

                                  const Text(
                                    'Job Name / Title Specification',
                                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF334155)),
                                  ),
                                  const SizedBox(height: 4),
                                  TextField(
                                    controller: _jobNameController,
                                    decoration: InputDecoration(
                                      hintText: 'e.g. Plumber, Master Pipe Specialist',
                                      prefixIcon: const Icon(Icons.badge_outlined, size: 18, color: Color(0xFF15803D)),
                                      filled: true,
                                      fillColor: Colors.white,
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
                                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFF15803D), width: 1.5)),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                          ],

                          const SizedBox(height: 8),

                          SizedBox(
                            width: double.infinity,
                            height: 48,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF0B1953),
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              onPressed: _handleStep1Next,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text(
                                      'Save Personal Info & Continue',
                                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  const Icon(Icons.arrow_forward, size: 18),
                                ],
                              ),
                            ),
                          ),
                        ]

                        // STEP 2: CONTACT DETAILS & ANTI-FAKE DATABASE UNIQUENESS CHECK
                        else if (_currentStep == 2) ...[
                          const Text(
                            'Mobile Phone Number',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF334155)),
                          ),
                          const SizedBox(height: 6),
                          TextField(
                            controller: _phoneController,
                            keyboardType: TextInputType.phone,
                            decoration: InputDecoration(
                              hintText: '+91 98765 43210',
                              prefixIcon: const Icon(Icons.phone_iphone, size: 19, color: Color(0xFF64748B)),
                              filled: true,
                              fillColor: const Color(0xFFF8FAFC),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(color: Color(0xFF0B1953), width: 1.5),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),

                          const Text(
                            'Email Address',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF334155)),
                          ),
                          const SizedBox(height: 6),
                          TextField(
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            decoration: InputDecoration(
                              hintText: 'you@example.com',
                              prefixIcon: const Icon(Icons.mail_outline, size: 19, color: Color(0xFF64748B)),
                              filled: true,
                              fillColor: const Color(0xFFF8FAFC),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(color: Color(0xFF0B1953), width: 1.5),
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),

                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEFF6FF),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: const Color(0xFFBFDBFE)),
                            ),
                            child: const Row(
                              children: [
                                Icon(Icons.shield_outlined, color: Color(0xFF1D4ED8), size: 20),
                                SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'Database Anti-Fake Check: Exactly 1 account allowed per unique Mobile & Email.',
                                    style: TextStyle(fontSize: 12, color: Color(0xFF1E40AF), fontWeight: FontWeight.w600),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 24),

                          SizedBox(
                            width: double.infinity,
                            height: 48,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF0B1953),
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              onPressed: _isLoading ? null : _handleStep2CheckAndNext,
                              child: _isLoading
                                  ? const SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                    )
                                  : Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Flexible(
                                          child: Text(
                                            'Check Database & Proceed to Verification',
                                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        const Icon(Icons.verified_user, size: 18),
                                      ],
                                    ),
                            ),
                          ),
                        ]

                        // STEP 3: DUAL VERIFICATION (MOBILE OTP + EMAIL OTP)
                        else if (_currentStep == 3) ...[
                          // SECTION 1: MOBILE OTP VERIFICATION
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: _isMobileVerified ? const Color(0xFFECFDF5) : const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: _isMobileVerified ? const Color(0xFF6EE7B7) : const Color(0xFFCBD5E1),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      _isMobileVerified ? Icons.check_circle : Icons.phone_android,
                                      color: _isMobileVerified ? const Color(0xFF059669) : const Color(0xFF0B1953),
                                      size: 20,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        '1. Mobile SMS OTP (${_phoneController.text.trim()})',
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.bold,
                                          color: _isMobileVerified ? const Color(0xFF047857) : const Color(0xFF0F172A),
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),

                                if (!_isMobileVerified) ...[
                                  Row(
                                    children: [
                                      Expanded(
                                        child: TextField(
                                          controller: _mobileOtpController,
                                          keyboardType: TextInputType.number,
                                          maxLength: 6,
                                          decoration: InputDecoration(
                                            counterText: '',
                                            hintText: 'Mobile OTP (6-digits)',
                                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                            enabledBorder: OutlineInputBorder(
                                              borderRadius: BorderRadius.circular(10),
                                              borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                                            ),
                                            focusedBorder: OutlineInputBorder(
                                              borderRadius: BorderRadius.circular(10),
                                              borderSide: const BorderSide(color: Color(0xFF0B1953)),
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      ElevatedButton(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: const Color(0xFF0B1953),
                                          foregroundColor: Colors.white,
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                        ),
                                        onPressed: _isLoading ? null : _handleSendMobileOtp,
                                        child: Text(_isMobileOtpSent ? 'Resend' : 'Send SMS'),
                                      ),
                                    ],
                                  ),
                                  if (_isMobileOtpSent) ...[
                                    const SizedBox(height: 8),
                                    SizedBox(
                                      width: double.infinity,
                                      child: OutlinedButton.icon(
                                        icon: const Icon(Icons.verified, size: 16),
                                        label: const Text('Verify Mobile OTP'),
                                        onPressed: _isLoading ? null : _handleVerifyMobileOtp,
                                      ),
                                    ),
                                  ],
                                ],

                                if (_mobileOtpNotice != null) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    _mobileOtpNotice!,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: _isMobileVerified ? const Color(0xFF047857) : const Color(0xFF059669),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),

                          // SECTION 2: EMAIL OTP VERIFICATION
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: _isEmailVerified ? const Color(0xFFECFDF5) : const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: _isEmailVerified ? const Color(0xFF6EE7B7) : const Color(0xFFCBD5E1),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      _isEmailVerified ? Icons.check_circle : Icons.mark_email_read,
                                      color: _isEmailVerified ? const Color(0xFF059669) : const Color(0xFF0B1953),
                                      size: 20,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        '2. Email Verification (${_emailController.text.trim()})',
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.bold,
                                          color: _isEmailVerified ? const Color(0xFF047857) : const Color(0xFF0F172A),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),

                                if (!_isEmailVerified) ...[
                                  Row(
                                    children: [
                                      Expanded(
                                        child: TextField(
                                          controller: _emailOtpController,
                                          keyboardType: TextInputType.number,
                                          maxLength: 6,
                                          decoration: InputDecoration(
                                            counterText: '',
                                            hintText: 'Email OTP (6-digits)',
                                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                            enabledBorder: OutlineInputBorder(
                                              borderRadius: BorderRadius.circular(10),
                                              borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                                            ),
                                            focusedBorder: OutlineInputBorder(
                                              borderRadius: BorderRadius.circular(10),
                                              borderSide: const BorderSide(color: Color(0xFF0B1953)),
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      ElevatedButton(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: const Color(0xFF0B1953),
                                          foregroundColor: Colors.white,
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                        ),
                                        onPressed: _isLoading ? null : _handleSendEmailOtp,
                                        child: Text(_isEmailOtpSent ? 'Resend' : 'Send Mail'),
                                      ),
                                    ],
                                  ),
                                  if (_isEmailOtpSent) ...[
                                    const SizedBox(height: 8),
                                    SizedBox(
                                      width: double.infinity,
                                      child: OutlinedButton.icon(
                                        icon: const Icon(Icons.verified, size: 16),
                                        label: const Text('Verify Email OTP'),
                                        onPressed: _isLoading ? null : _handleVerifyEmailOtp,
                                      ),
                                    ),
                                  ],
                                ],

                                if (_emailOtpNotice != null) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    _emailOtpNotice!,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: _isEmailVerified ? const Color(0xFF047857) : const Color(0xFF059669),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: 24),

                          // FINAL CREATE ACCOUNT BUTTON (ONLY ENABLED WHEN BOTH MOBILE & EMAIL ARE VERIFIED)
                          SizedBox(
                            width: double.infinity,
                            height: 50,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: (_isMobileVerified && _isEmailVerified) ? const Color(0xFF059669) : const Color(0xFF94A3B8),
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                elevation: (_isMobileVerified && _isEmailVerified) ? 2 : 0,
                              ),
                              onPressed: (_isMobileVerified && _isEmailVerified && !_isLoading) ? _handleFinalAccountCreation : null,
                              child: _isLoading
                                  ? const SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                    )
                                  : Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon((_isMobileVerified && _isEmailVerified) ? Icons.check_circle_outline : Icons.lock_clock, size: 18),
                                        const SizedBox(width: 6),
                                        Flexible(
                                          child: FittedBox(
                                            fit: BoxFit.scaleDown,
                                            child: Text(
                                              (_isMobileVerified && _isEmailVerified) ? 'Complete Account Creation' : 'Verify Mobile & Email to Create Account',
                                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Footer: Already have an account? Log In
                  Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const Text(
                        'Already have an account? ',
                        style: TextStyle(color: Color(0xFF64748B), fontSize: 14),
                      ),
                      GestureDetector(
                        onTap: widget.onGoToLogin,
                        child: const Text(
                          'Log In',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0B1953),
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
