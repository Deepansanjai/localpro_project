import 'package:flutter/material.dart';
import '../../../core/widgets/localpro_logo.dart';
import 'login_screen.dart';

/// First Screen presented to unauthenticated users.
/// Displays ONLY user type selection (Customer vs Professional) and directs
/// the user to their dedicated portal login page.
class RoleSelectionScreen extends StatelessWidget {
  final Function(UserRole role) onSelectRole;

  const RoleSelectionScreen({
    super.key,
    required this.onSelectRole,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFAFAFA),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 32.0),
            child: Container(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // App Branding Logo
                  const Center(
                    child: LocalProLogo(size: 42, fontSize: 30),
                  ),
                  const SizedBox(height: 24),

                  // Welcome Header
                  const Text(
                    'Select Account Type',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Please select how you want to use LocalPro to continue to your login page.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      color: Color(0xFF64748B),
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 36),

                  // ── Option 1: Customer / User Card ──
                  _buildRoleCard(
                    context: context,
                    role: UserRole.customer,
                    title: 'Customer / User Login',
                    subtitle: 'Book expert services, find local pros & track bookings',
                    badgeText: 'Customer Portal',
                    icon: Icons.person_pin_circle_outlined,
                    accentColor: const Color(0xFF0B1953),
                    backgroundColor: const Color(0xFFEFF6FF),
                    onTap: () => onSelectRole(UserRole.customer),
                  ),

                  const SizedBox(height: 20),

                  // ── Option 2: Professional / Worker Card ──
                  _buildRoleCard(
                    context: context,
                    role: UserRole.professional,
                    title: 'Professional / Worker Login',
                    subtitle: 'Accept job requests, manage services & track daily earnings',
                    badgeText: 'Worker Portal',
                    icon: Icons.engineering_outlined,
                    accentColor: const Color(0xFF4338CA),
                    backgroundColor: const Color(0xFFEEF2FF),
                    onTap: () => onSelectRole(UserRole.professional),
                  ),

                  const SizedBox(height: 40),

                  // Footer Security Note
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.shield_outlined, size: 16, color: Colors.grey.shade500),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'Secure Hyperlocal Marketplace Access',
                          style: TextStyle(fontSize: 12, color: Colors.grey.shade600, fontWeight: FontWeight.w500),
                          overflow: TextOverflow.ellipsis,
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

  Widget _buildRoleCard({
    required BuildContext context,
    required UserRole role,
    required String title,
    required String subtitle,
    required String badgeText,
    required IconData icon,
    required Color accentColor,
    required Color backgroundColor,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      elevation: 0,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFE2E8F0), width: 1.5),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: backgroundColor,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(icon, color: accentColor, size: 32),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: backgroundColor,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        badgeText.toUpperCase(),
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: accentColor,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF64748B),
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                Icons.arrow_forward_ios_rounded,
                color: Color(0xFF94A3B8),
                size: 18,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
