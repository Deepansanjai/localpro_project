import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/widgets/localpro_logo.dart';
import '../../../core/services/firebase_metrics_service.dart';
import '../../../core/services/session_persistence_service.dart';
import '../../../core/services/otp_auth_service.dart';

enum UserRole { customer, professional }
enum LoginMethod { mobile, email }

class LoginScreen extends StatefulWidget {
  final UserRole initialRole;
  final Function(UserRole role) onLoginSuccess;
  final VoidCallback? onShowSplash;
  final VoidCallback? onGoToRegister;
  final VoidCallback? onBackToRoleSelection;

  const LoginScreen({
    super.key,
    this.initialRole = UserRole.customer,
    required this.onLoginSuccess,
    this.onShowSplash,
    this.onGoToRegister,
    this.onBackToRoleSelection,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  late UserRole _selectedRole;
  LoginMethod _loginMethod = LoginMethod.mobile;

  // Mobile OTP Login Controllers
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _mobileOtpController = TextEditingController();
  bool _isMobileOtpSent = false;

  // Email OTP Login Controllers
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _emailOtpController = TextEditingController();
  bool _isEmailOtpSent = false;

  bool _isLoading = false;
  String? _errorMessage;
  String? _successMessage;

  @override
  void initState() {
    super.initState();
    _selectedRole = widget.initialRole;
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _mobileOtpController.dispose();
    _emailController.dispose();
    _emailOtpController.dispose();
    super.dispose();
  }

  void _showNoAccountDialog(String details) {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Row(
          children: [
            Icon(Icons.person_off_outlined, color: Color(0xFFDC2626), size: 26),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'No Registered Account',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Color(0xFF0F172A)),
              ),
            ),
          ],
        ),
        content: Text(
          'There is no existing account registered with "$details". Please create an account to proceed.',
          style: const TextStyle(fontSize: 14, color: Color(0xFF334155), height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: Color(0xFF64748B))),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0B1953),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            ),
            onPressed: () {
              Navigator.pop(ctx);
              widget.onGoToRegister?.call();
            },
            child: const Text('Create Account', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  // Send Mobile OTP
  Future<void> _handleSendMobileOtp() async {
    final phone = _phoneController.text.trim();
    if (phone.isEmpty || phone.length < 7) {
      setState(() => _errorMessage = 'Please enter a valid mobile phone number.');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _successMessage = null;
    });

    final userProfile = await OtpAuthService().findUserByPhoneOrEmail(phone);
    if (!mounted) return;

    if (userProfile == null) {
      setState(() => _isLoading = false);
      _showNoAccountDialog(phone);
      return;
    }

    final res = await OtpAuthService().sendOtp(phone);
    if (!mounted) return;

    setState(() => _isLoading = false);

    if (res['success'] == true) {
      final code = res['otp'] as String;
      setState(() {
        _isMobileOtpSent = true;
        _successMessage = 'SMS OTP sent by database! Verification Code: $code';
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Mobile OTP Sent by Database: $code', style: const TextStyle(fontWeight: FontWeight.bold)),
          backgroundColor: const Color(0xFF059669),
          duration: const Duration(seconds: 8),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
    } else {
      setState(() => _errorMessage = res['message'] as String? ?? 'Failed to send Mobile OTP.');
    }
  }

  // Verify Mobile OTP & Login
  Future<void> _handleVerifyMobileOtp() async {
    final phone = _phoneController.text.trim();
    final otp = _mobileOtpController.text.trim();

    if (phone.isEmpty || otp.isEmpty) {
      setState(() => _errorMessage = 'Please enter the Mobile OTP code.');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final verifyRes = await OtpAuthService().verifyOtp(phone, otp);
    if (!mounted) return;

    if (verifyRes['success'] != true) {
      setState(() {
        _isLoading = false;
        _errorMessage = verifyRes['message'] as String? ?? 'Invalid Mobile OTP code. OTP does not match.';
      });
      return;
    }

    final existingProfile = await OtpAuthService().findUserByPhoneOrEmail(phone);
    final targetEmail = existingProfile?['email']?.toString() ?? '${OtpAuthService().normalizePhone(phone)}@localpro.app';

    // Pre-save role and existing professional profile info before FirebaseAuth sign in to prevent race conditions
    await SessionPersistenceService.instance.saveUserRole(_selectedRole == UserRole.professional ? 'professional' : 'customer');
    Map<String, dynamic>? proProfile;
    if (_selectedRole == UserRole.professional) {
      proProfile = await FirebaseMetricsService().findProfessionalByPhoneOrEmail(phone);
      if (proProfile != null) {
        final isReg = proProfile['isWorkerRegistered'] == true || proProfile['onboardingCompleted'] == true || proProfile['profileCompleted'] == true;
        final vStatus = proProfile['verificationStatus']?.toString() ?? (proProfile['isVerified'] == true ? 'verified' : 'under_review');
        await SessionPersistenceService.instance.saveRegisteredWorkerLocally(proProfile);
        final oldId = proProfile['uid'] ?? proProfile['id'];
        if (oldId != null && oldId.toString().isNotEmpty) {
          await SessionPersistenceService.instance.saveWorkerRegistrationState(oldId.toString(), isReg);
          await SessionPersistenceService.instance.saveVerificationStatusLocally(oldId.toString(), vStatus);
        }
      }
    }

    // Authenticate with Firebase Authentication
    final authUser = await OtpAuthService().ensureFirebaseAuthUser(
      email: targetEmail,
      phone: phone,
    );

    final effectiveUid = authUser?.uid ?? existingProfile?['uid'] ?? 'usr_${phone.replaceAll(RegExp(r'\D'), '')}';
    final effectiveEmail = authUser?.email ?? targetEmail;
    final effectiveName = authUser?.displayName ?? existingProfile?['name'] ?? 'LocalPro User';
    final effectiveAge = existingProfile?['age'] as String?;
    final effectiveDob = existingProfile?['dob'] as String?;
    final roleName = _selectedRole == UserRole.customer ? 'customer' : 'worker';

    await SessionPersistenceService.instance.saveLastUserId(effectiveUid);

    await FirebaseMetricsService().recordUserLogin(
      email: effectiveEmail,
      role: roleName,
      name: effectiveName,
      age: effectiveAge,
      dob: effectiveDob,
      phone: phone,
      userId: effectiveUid,
      loginType: 'passwordless_mobile_otp_login',
    );

    // If logging in as professional, restore and link professional profile to Firebase Auth UID
    if (_selectedRole == UserRole.professional) {
      proProfile ??= await FirebaseMetricsService().getProfessionalProfile(effectiveUid) ??
          await FirebaseMetricsService().findProfessionalByPhoneOrEmail(phone);

      if (proProfile != null) {
        final isReg = proProfile['isWorkerRegistered'] == true || proProfile['onboardingCompleted'] == true || proProfile['profileCompleted'] == true;
        final vStatus = proProfile['verificationStatus']?.toString() ?? (proProfile['isVerified'] == true ? 'verified' : 'under_review');
        await SessionPersistenceService.instance.saveWorkerRegistrationState(effectiveUid, isReg);
        await SessionPersistenceService.instance.saveVerificationStatusLocally(effectiveUid, vStatus);
        await SessionPersistenceService.instance.saveRegisteredWorkerLocally(proProfile);

        // Link profile to authenticated UID in Firestore if not already linked
        if (Firebase.apps.isNotEmpty) {
          proProfile['uid'] = effectiveUid;
          proProfile['id'] = effectiveUid;
          await FirebaseFirestore.instance.collection('professionals').doc(effectiveUid).set(proProfile, SetOptions(merge: true));
          await FirebaseFirestore.instance.collection('workers').doc(effectiveUid).set(proProfile, SetOptions(merge: true));
          await FirebaseFirestore.instance.collection('users').doc(effectiveUid).set({
            'role': 'professional',
            'isWorkerRegistered': isReg,
            'onboardingCompleted': isReg,
          }, SetOptions(merge: true));
        }
      }
    }

    if (mounted) {
      setState(() => _isLoading = false);
      widget.onLoginSuccess(_selectedRole);
    }
  }

  // Send Email OTP
  Future<void> _handleSendEmailOtp() async {
    final email = _emailController.text.trim().toLowerCase();
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _errorMessage = 'Please enter a valid email address.');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _successMessage = null;
    });

    final userProfile = await OtpAuthService().findUserByPhoneOrEmail(email);
    if (!mounted) return;

    if (userProfile == null) {
      setState(() => _isLoading = false);
      _showNoAccountDialog(email);
      return;
    }

    final res = await OtpAuthService().sendEmailOtp(email);
    if (!mounted) return;

    setState(() => _isLoading = false);

    if (res['success'] == true) {
      final code = res['otp'] as String;
      setState(() {
        _isEmailOtpSent = true;
        _successMessage = 'Verification email sent by database! Code: $code';
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Email Verification Code Sent: $code', style: const TextStyle(fontWeight: FontWeight.bold)),
          backgroundColor: const Color(0xFF059669),
          duration: const Duration(seconds: 8),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
    } else {
      setState(() => _errorMessage = res['message'] as String? ?? 'Failed to send Email OTP.');
    }
  }

  // Verify Email OTP & Login
  Future<void> _handleVerifyEmailOtp() async {
    final email = _emailController.text.trim().toLowerCase();
    final otp = _emailOtpController.text.trim();

    if (email.isEmpty || otp.isEmpty) {
      setState(() => _errorMessage = 'Please enter the Email OTP code.');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final verifyRes = await OtpAuthService().verifyEmailOtp(email, otp);
    if (!mounted) return;

    if (verifyRes['success'] != true) {
      setState(() {
        _isLoading = false;
        _errorMessage = verifyRes['message'] as String? ?? 'Invalid Email OTP code. OTP does not match.';
      });
      return;
    }

    final existingProfile = await OtpAuthService().findUserByPhoneOrEmail(email);
    final targetPhone = existingProfile?['phone']?.toString() ?? '';

    // Pre-save role and existing professional profile info before FirebaseAuth sign in to prevent race conditions
    await SessionPersistenceService.instance.saveUserRole(_selectedRole == UserRole.professional ? 'professional' : 'customer');
    Map<String, dynamic>? proProfile;
    if (_selectedRole == UserRole.professional) {
      proProfile = await FirebaseMetricsService().findProfessionalByPhoneOrEmail(email);
      if (proProfile != null) {
        final isReg = proProfile['isWorkerRegistered'] == true || proProfile['onboardingCompleted'] == true || proProfile['profileCompleted'] == true;
        final vStatus = proProfile['verificationStatus']?.toString() ?? (proProfile['isVerified'] == true ? 'verified' : 'under_review');
        await SessionPersistenceService.instance.saveRegisteredWorkerLocally(proProfile);
        final oldId = proProfile['uid'] ?? proProfile['id'];
        if (oldId != null && oldId.toString().isNotEmpty) {
          await SessionPersistenceService.instance.saveWorkerRegistrationState(oldId.toString(), isReg);
          await SessionPersistenceService.instance.saveVerificationStatusLocally(oldId.toString(), vStatus);
        }
      }
    }

    // Authenticate with Firebase Authentication
    final authUser = await OtpAuthService().ensureFirebaseAuthUser(
      email: email,
      phone: targetPhone,
    );

    final effectiveUid = authUser?.uid ?? existingProfile?['uid'] ?? 'usr_${email.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_')}';
    final effectiveName = authUser?.displayName ?? existingProfile?['name'] ?? email.split('@').first;
    final effectivePhone = targetPhone;
    final effectiveAge = existingProfile?['age'] as String?;
    final effectiveDob = existingProfile?['dob'] as String?;
    final roleName = _selectedRole == UserRole.customer ? 'customer' : 'worker';

    await SessionPersistenceService.instance.saveLastUserId(effectiveUid);

    await FirebaseMetricsService().recordUserLogin(
      email: email,
      role: roleName,
      name: effectiveName,
      age: effectiveAge,
      dob: effectiveDob,
      phone: effectivePhone,
      userId: effectiveUid,
      loginType: 'passwordless_email_otp_login',
    );

    // If logging in as professional, restore and link professional profile to Firebase Auth UID
    if (_selectedRole == UserRole.professional) {
      proProfile ??= await FirebaseMetricsService().getProfessionalProfile(effectiveUid) ??
          await FirebaseMetricsService().findProfessionalByPhoneOrEmail(email);

      if (proProfile != null) {
        final isReg = proProfile['isWorkerRegistered'] == true || proProfile['onboardingCompleted'] == true || proProfile['profileCompleted'] == true;
        final vStatus = proProfile['verificationStatus']?.toString() ?? (proProfile['isVerified'] == true ? 'verified' : 'under_review');
        await SessionPersistenceService.instance.saveWorkerRegistrationState(effectiveUid, isReg);
        await SessionPersistenceService.instance.saveVerificationStatusLocally(effectiveUid, vStatus);
        await SessionPersistenceService.instance.saveRegisteredWorkerLocally(proProfile);

        // Link profile to authenticated UID in Firestore if not already linked
        if (Firebase.apps.isNotEmpty) {
          proProfile['uid'] = effectiveUid;
          proProfile['id'] = effectiveUid;
          await FirebaseFirestore.instance.collection('professionals').doc(effectiveUid).set(proProfile, SetOptions(merge: true));
          await FirebaseFirestore.instance.collection('workers').doc(effectiveUid).set(proProfile, SetOptions(merge: true));
          await FirebaseFirestore.instance.collection('users').doc(effectiveUid).set({
            'role': 'professional',
            'isWorkerRegistered': isReg,
            'onboardingCompleted': isReg,
          }, SetOptions(merge: true));
        }
      }
    }

    if (mounted) {
      setState(() => _isLoading = false);
      widget.onLoginSuccess(_selectedRole);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isCustomer = _selectedRole == UserRole.customer;

    return Scaffold(
      backgroundColor: const Color(0xFFFAFAFA),
      appBar: widget.onBackToRoleSelection != null
          ? AppBar(
              backgroundColor: Colors.transparent,
              elevation: 0,
              leading: IconButton(
                icon: const Icon(Icons.arrow_back, color: Color(0xFF0F172A)),
                onPressed: widget.onBackToRoleSelection,
                tooltip: 'Back to Account Type Selection',
              ),
              title: const Text(
                'Change Account Type',
                style: TextStyle(fontSize: 14, color: Color(0xFF64748B), fontWeight: FontWeight.w600),
              ),
            )
          : null,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
            child: Container(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Logo Header
                  Center(
                    child: InkWell(
                      onTap: widget.onShowSplash,
                      borderRadius: BorderRadius.circular(12),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        child: LocalProLogo(size: 36, fontSize: 26),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Dedicated Portal Badge & Welcome Header
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        color: isCustomer ? const Color(0xFFEFF6FF) : const Color(0xFFEEF2FF),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: isCustomer ? const Color(0xFFBFDBFE) : const Color(0xFFC7D2FE)),
                      ),
                      child: Text(
                        isCustomer ? 'PASSWORDLESS CUSTOMER SIGN IN' : 'PASSWORDLESS WORKER SIGN IN',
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
                    isCustomer ? 'Customer Sign In' : 'Professional Sign In',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    isCustomer
                        ? 'Sign in passwordlessly with Mobile or Email OTP'
                        : 'Sign in to access your worker dashboard & jobs',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 14,
                      color: Color(0xFF64748B),
                    ),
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
                        // Toggle Segmented Control: Mobile OTP vs Email OTP
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: GestureDetector(
                                  onTap: () {
                                    setState(() {
                                      _loginMethod = LoginMethod.mobile;
                                      _errorMessage = null;
                                      _successMessage = null;
                                    });
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(vertical: 10),
                                    decoration: BoxDecoration(
                                      color: _loginMethod == LoginMethod.mobile ? Colors.white : Colors.transparent,
                                      borderRadius: BorderRadius.circular(9),
                                      boxShadow: _loginMethod == LoginMethod.mobile
                                          ? [
                                              BoxShadow(
                                                color: Colors.black.withValues(alpha: 0.04),
                                                blurRadius: 4,
                                                offset: const Offset(0, 2),
                                              ),
                                            ]
                                          : null,
                                    ),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.phone_iphone_rounded,
                                          size: 16,
                                          color: _loginMethod == LoginMethod.mobile
                                              ? const Color(0xFF0B1953)
                                              : const Color(0xFF64748B),
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          'Mobile OTP',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.bold,
                                            color: _loginMethod == LoginMethod.mobile
                                                ? const Color(0xFF0B1953)
                                                : const Color(0xFF64748B),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              Expanded(
                                child: GestureDetector(
                                  onTap: () {
                                    setState(() {
                                      _loginMethod = LoginMethod.email;
                                      _errorMessage = null;
                                      _successMessage = null;
                                    });
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(vertical: 10),
                                    decoration: BoxDecoration(
                                      color: _loginMethod == LoginMethod.email ? Colors.white : Colors.transparent,
                                      borderRadius: BorderRadius.circular(9),
                                      boxShadow: _loginMethod == LoginMethod.email
                                          ? [
                                              BoxShadow(
                                                color: Colors.black.withValues(alpha: 0.04),
                                                blurRadius: 4,
                                                offset: const Offset(0, 2),
                                              ),
                                            ]
                                          : null,
                                    ),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.email_outlined,
                                          size: 16,
                                          color: _loginMethod == LoginMethod.email
                                              ? const Color(0xFF0B1953)
                                              : const Color(0xFF64748B),
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          'Email OTP',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.bold,
                                            color: _loginMethod == LoginMethod.email
                                                ? const Color(0xFF0B1953)
                                                : const Color(0xFF64748B),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),

                        // Error Banner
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
                                const Icon(Icons.error_outline, color: Color(0xFFDC2626), size: 20),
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

                        // Success Banner
                        if (_successMessage != null) ...[
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFECFDF5),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: const Color(0xFF6EE7B7)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.check_circle_outline, color: Color(0xFF059669), size: 20),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _successMessage!,
                                    style: const TextStyle(color: Color(0xFF047857), fontSize: 13, fontWeight: FontWeight.w600),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],

                        // METHOD 1: MOBILE NUMBER OTP LOGIN FORM
                        if (_loginMethod == LoginMethod.mobile) ...[
                          const Text(
                            'Mobile Phone Number',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF334155),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _phoneController,
                                  keyboardType: TextInputType.phone,
                                  enabled: !_isMobileOtpSent,
                                  decoration: InputDecoration(
                                    hintText: '+91 98765 43210',
                                    prefixIcon: const Icon(Icons.phone_outlined, size: 19, color: Color(0xFF64748B)),
                                    filled: true,
                                    fillColor: _isMobileOtpSent ? const Color(0xFFF1F5F9) : const Color(0xFFF8FAFC),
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
                              ),
                              const SizedBox(width: 8),
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: _isMobileOtpSent ? const Color(0xFF64748B) : const Color(0xFF0B1953),
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                                onPressed: _isLoading ? null : _handleSendMobileOtp,
                                child: Text(_isMobileOtpSent ? 'Resend' : 'Send OTP'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),

                          if (_isMobileOtpSent) ...[
                            const Text(
                              'Enter SMS OTP Code (Sent by Database)',
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF334155)),
                            ),
                            const SizedBox(height: 6),
                            TextField(
                              controller: _mobileOtpController,
                              keyboardType: TextInputType.number,
                              maxLength: 6,
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, letterSpacing: 4),
                              decoration: InputDecoration(
                                counterText: '',
                                hintText: '123456',
                                prefixIcon: const Icon(Icons.security, size: 19, color: Color(0xFF059669)),
                                filled: true,
                                fillColor: const Color(0xFFF8FAFC),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(color: Color(0xFF059669), width: 1.5),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(color: Color(0xFF0B1953), width: 2),
                                ),
                              ),
                            ),
                            const SizedBox(height: 20),

                            SizedBox(
                              width: double.infinity,
                              height: 48,
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF059669),
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                                onPressed: _isLoading ? null : _handleVerifyMobileOtp,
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
                                          const Icon(Icons.verified_user, size: 18),
                                          const SizedBox(width: 8),
                                          Flexible(
                                            child: FittedBox(
                                              fit: BoxFit.scaleDown,
                                              child: const Text('Verify Mobile OTP & Login', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                                            ),
                                          ),
                                        ],
                                      ),
                              ),
                            ),
                          ],
                        ]

                        // METHOD 2: EMAIL OTP LOGIN FORM
                        else ...[
                          const Text(
                            'Email Address',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF334155)),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _emailController,
                                  keyboardType: TextInputType.emailAddress,
                                  enabled: !_isEmailOtpSent,
                                  decoration: InputDecoration(
                                    hintText: 'you@example.com',
                                    prefixIcon: const Icon(Icons.mail_outline, size: 19, color: Color(0xFF64748B)),
                                    filled: true,
                                    fillColor: _isEmailOtpSent ? const Color(0xFFF1F5F9) : const Color(0xFFF8FAFC),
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
                              ),
                              const SizedBox(width: 8),
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: _isEmailOtpSent ? const Color(0xFF64748B) : const Color(0xFF0B1953),
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                                onPressed: _isLoading ? null : _handleSendEmailOtp,
                                child: Text(_isEmailOtpSent ? 'Resend' : 'Send OTP'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),

                          if (_isEmailOtpSent) ...[
                            const Text(
                              'Enter Email OTP Code (Sent by Database)',
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF334155)),
                            ),
                            const SizedBox(height: 6),
                            TextField(
                              controller: _emailOtpController,
                              keyboardType: TextInputType.number,
                              maxLength: 6,
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, letterSpacing: 4),
                              decoration: InputDecoration(
                                counterText: '',
                                hintText: '123456',
                                prefixIcon: const Icon(Icons.mark_email_read_outlined, size: 19, color: Color(0xFF059669)),
                                filled: true,
                                fillColor: const Color(0xFFF8FAFC),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(color: Color(0xFF059669), width: 1.5),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(color: Color(0xFF0B1953), width: 2),
                                ),
                              ),
                            ),
                            const SizedBox(height: 20),

                            SizedBox(
                              width: double.infinity,
                              height: 48,
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF059669),
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                                onPressed: _isLoading ? null : _handleVerifyEmailOtp,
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
                                          const Icon(Icons.verified_user, size: 18),
                                          const SizedBox(width: 8),
                                          Flexible(
                                            child: FittedBox(
                                              fit: BoxFit.scaleDown,
                                              child: const Text('Verify Email OTP & Login', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                                            ),
                                          ),
                                        ],
                                      ),
                              ),
                            ),
                          ],
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Footer: Don't have an account? Create Account
                  Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const Text(
                        "Don't have an account? ",
                        style: TextStyle(color: Color(0xFF64748B), fontSize: 14),
                      ),
                      GestureDetector(
                        onTap: widget.onGoToRegister ?? () => widget.onLoginSuccess(_selectedRole),
                        child: const Text(
                          'Create Account',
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
