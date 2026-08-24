import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../core/services/firebase_metrics_service.dart';
import 'worker_onboarding_wizard.dart';

/// Screen displayed when a professional worker's account verification is:
/// - Submitted / Under Review
/// - Rejected (with resubmission action)
class WorkerVerificationStatusScreen extends StatefulWidget {
  final Map<String, dynamic>? initialProfile;
  final VoidCallback onRefresh;
  final VoidCallback? onSwitchToCustomer;
  final VoidCallback? onLogout;

  const WorkerVerificationStatusScreen({
    super.key,
    this.initialProfile,
    required this.onRefresh,
    this.onSwitchToCustomer,
    this.onLogout,
  });

  @override
  State<WorkerVerificationStatusScreen> createState() => _WorkerVerificationStatusScreenState();
}

class _WorkerVerificationStatusScreenState extends State<WorkerVerificationStatusScreen> {
  bool _isRefreshing = false;
  Map<String, dynamic> _profile = {};
  bool _isResubmitting = false;

  @override
  void initState() {
    super.initState();
    _profile = widget.initialProfile ?? {};
    _loadLatestProfile();
  }

  Future<void> _loadLatestProfile() async {
    setState(() => _isRefreshing = true);
    String uid = '';
    if (Firebase.apps.isNotEmpty) {
      uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    }
    if (uid.isEmpty) {
      uid = _profile['uid'] ?? _profile['id'] ?? '';
    }

    if (uid.isNotEmpty) {
      final latest = await FirebaseMetricsService().getProfessionalProfile(uid);
      if (latest != null && mounted) {
        setState(() {
          _profile = latest;
        });
      }
    }
    if (mounted) {
      setState(() => _isRefreshing = false);
    }
  }

  void _handleResubmit() {
    setState(() => _isResubmitting = true);
  }

  @override
  Widget build(BuildContext context) {
    if (_isResubmitting) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Update Verification Details', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => setState(() => _isResubmitting = false),
          ),
        ),
        body: WorkerOnboardingWizard(
          onCompleted: () async {
            await _loadLatestProfile();
            setState(() => _isResubmitting = false);
            widget.onRefresh();
          },
        ),
      );
    }

    final status = _profile['verificationStatus']?.toString() ?? 'under_review';
    final isRejected = status == 'rejected';
    final name = _profile['name'] ?? _profile['fullName'] ?? 'LocalPro Specialist';
    final category = _profile['category'] ?? _profile['primaryCategory'] ?? 'Service Specialist';
    final phone = _profile['phone'] ?? '';
    final email = _profile['email'] ?? '';
    final dlNumber = _profile['dlNumber'] ?? 'N/A';
    final aadhaarNumber = _profile['aadhaarNumber'] ?? 'N/A';
    final rejectionReason = _profile['rejectionReason'] ?? _profile['rejectionNote'] ?? 'Some document details need correction.';

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text('Verification Status', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        actions: [
          if (widget.onLogout != null)
            IconButton(
              icon: const Icon(Icons.logout, color: LocalProColors.error),
              tooltip: 'Logout',
              onPressed: widget.onLogout,
            ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _loadLatestProfile,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const SizedBox(height: 12),
                // Status Header Card
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: isRejected ? const Color(0xFFFEF2F2) : const Color(0xFFFFFBEB),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isRejected ? const Color(0xFFFCA5A5) : const Color(0xFFFDE68A),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.04),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: isRejected ? const Color(0xFFFEE2E2) : const Color(0xFFFEF3C7),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          isRejected ? Icons.gavel : Icons.hourglass_top_rounded,
                          size: 44,
                          color: isRejected ? const Color(0xFFDC2626) : const Color(0xFFD97706),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        isRejected ? 'Action Required: Verification Pending Fix' : 'Verification Under Review',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: isRejected ? const Color(0xFF991B1B) : const Color(0xFF92400E),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        isRejected
                            ? 'Your submitted details require updates. Reason: $rejectionReason'
                            : 'Thank you for registering, $name! Your professional profile and identity verification documents are being reviewed by the LocalPro verification team.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.4,
                          color: isRejected ? const Color(0xFF7F1D1D) : const Color(0xFF78350F),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Application Summary Card
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.assignment_ind_outlined, color: Color(0xFF0B1953), size: 22),
                          SizedBox(width: 8),
                          Text(
                            'Submitted Account Details',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                          ),
                        ],
                      ),
                      const Divider(height: 24),
                      _buildDetailRow('Full Name', name),
                      _buildDetailRow('Primary Specialty', category),
                      _buildDetailRow('Mobile Phone', phone),
                      if (email.isNotEmpty) _buildDetailRow('Email Address', email),
                      _buildDetailRow('Driving License (DL)', dlNumber),
                      _buildDetailRow('Aadhaar Number', aadhaarNumber),
                      _buildDetailRow('Current Status', isRejected ? 'REJECTED / ACTION NEEDED' : 'UNDER REVIEW'),
                    ],
                  ),
                ),
                const SizedBox(height: 28),

                // Primary Action Button
                if (isRejected)
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFDC2626),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        elevation: 2,
                      ),
                      onPressed: _handleResubmit,
                      icon: const Icon(Icons.edit_document),
                      label: const Text('Update & Resubmit Documents', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    ),
                  )
                else
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0B1953),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        elevation: 2,
                      ),
                      onPressed: _isRefreshing ? null : _loadLatestProfile,
                      icon: _isRefreshing
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                          : const Icon(Icons.refresh),
                      label: Text(
                        _isRefreshing ? 'Checking Status...' : 'Check Verification Status',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),

                const SizedBox(height: 16),
                const Text(
                  'Verification usually takes 2-24 hours. You will receive access to your worker dashboard automatically once approved.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: Color(0xFF64748B), height: 1.4),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 13, color: Color(0xFF64748B))),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xFF0F172A)),
            ),
          ),
        ],
      ),
    );
  }
}
