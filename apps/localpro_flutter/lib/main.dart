import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'firebase_options.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/design_tokens.dart';
import 'core/services/localpro_api_service.dart';
import 'core/services/notification_service.dart';
import 'core/services/firebase_metrics_service.dart';
import 'core/services/session_persistence_service.dart';
import 'core/widgets/notification_overlay.dart';
import 'features/auth/screens/app_splash_screen.dart';
import 'features/auth/screens/logo_splash_screen.dart';
import 'features/auth/screens/role_selection_screen.dart';
import 'features/auth/screens/login_screen.dart';
import 'features/auth/screens/register_screen.dart';
import 'features/customer/screens/customer_home_screen.dart';
import 'features/customer/screens/ai_problem_description_screen.dart';
import 'features/customer/screens/best_matches_screen.dart';
import 'features/customer/screens/messages_screen.dart';
import 'features/customer/screens/profile_screen.dart';
import 'features/worker/screens/worker_dashboard_screen.dart';
import 'features/worker/screens/worker_onboarding_wizard.dart';
import 'features/worker/screens/worker_profile_screen.dart';
import 'features/worker/screens/worker_verification_status_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase with DefaultFirebaseOptions
  await _initFirebase();

  runApp(
    ChangeNotifierProvider(
      create: (_) => LocalProApiService(),
      child: const LocalProApp(),
    ),
  );
}

Future<void> _initFirebase() async {
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    debugPrint('Firebase initialized successfully for LocalPro (localpro-d52bc)!');
    // Initialize FCM notification service
    await NotificationService().initialize();
    debugPrint('NotificationService: FCM initialized.');
  } catch (e) {
    debugPrint('Firebase notice: $e. App running in resilient LocalPro mode.');
  }
}

class LocalProApp extends StatelessWidget {
  const LocalProApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'LocalPro',
      debugShowCheckedModeBanner: false,
      theme: LocalProTheme.lightTheme,
      // Wrap with NotificationOverlay for system-wide FSM booking banners
      home: const NotificationOverlay(child: AppRoleShell()),
    );
  }
}

class AppRoleShell extends StatefulWidget {
  const AppRoleShell({super.key});

  @override
  State<AppRoleShell> createState() => _AppRoleShellState();
}

class _AppRoleShellState extends State<AppRoleShell> {
  bool _showSplash = true;
  bool _showDescriptiveScreen = true;
  bool _showRegisterScreen = false;
  bool _isLoggedIn = false;
  bool _isWorkerRegistered = false;
  String _verificationStatus = 'verified';
  Map<String, dynamic>? _proProfile;
  UserRole? _selectedInitialRole;
  UserRole _userRole = UserRole.customer;
  int _currentTab = 0;
  StreamSubscription<User?>? _authSubscription;

  @override
  void initState() {
    super.initState();
    _restorePersistedSessionState();
    _listenToAuthChanges();
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  Future<void> _restorePersistedSessionState() async {
    final hasSeenSplash = await SessionPersistenceService.instance.getHasSeenSplash();
    final savedTab = await SessionPersistenceService.instance.getCurrentTab();
    final savedRoleStr = await SessionPersistenceService.instance.getUserRole();
    final isLoggedInSaved = await SessionPersistenceService.instance.getIsLoggedIn();
    final lastUserId = await SessionPersistenceService.instance.getLastUserId();

    UserRole restoredRole = UserRole.customer;
    if (savedRoleStr == 'professional' || savedRoleStr == 'worker') {
      restoredRole = UserRole.professional;
    }

    bool isWorkerReg = false;
    String vStatus = 'verified';
    Map<String, dynamic>? proProf;
    String uid = lastUserId ?? '';
    if (Firebase.apps.isNotEmpty) {
      await FirebaseMetricsService().ensureFirebaseAuth();
      uid = FirebaseAuth.instance.currentUser?.uid ?? uid;
    }
    if (uid.isNotEmpty) {
      proProf = await FirebaseMetricsService().getProfessionalProfile(uid);
      if (proProf != null) {
        isWorkerReg = proProf['isWorkerRegistered'] == true || proProf['onboardingCompleted'] == true;
        vStatus = proProf['verificationStatus']?.toString() ?? (proProf['isVerified'] == true ? 'verified' : 'under_review');
      } else {
        isWorkerReg = await SessionPersistenceService.instance.getWorkerRegistrationState(uid);
        final statusMap = await SessionPersistenceService.instance.getVerificationStatusLocally(uid);
        vStatus = statusMap['status'] ?? 'verified';
      }
    }

    if (mounted) {
      setState(() {
        if (hasSeenSplash) {
          _showSplash = false;
          _showDescriptiveScreen = false;
        }
        if (isLoggedInSaved && lastUserId != null && lastUserId.isNotEmpty) {
          _isLoggedIn = true;
          _showSplash = false;
          _showDescriptiveScreen = false;
        }
        _userRole = restoredRole;
        _isWorkerRegistered = isWorkerReg;
        _verificationStatus = vStatus;
        _proProfile = proProf;
        _currentTab = savedTab;
      });
    }
  }

  void _listenToAuthChanges() {
    try {
      if (Firebase.apps.isNotEmpty) {
        _authSubscription = FirebaseAuth.instance.authStateChanges().listen((User? user) async {
          if (!mounted) return;
          if (user != null) {
            // Fetch professional profile first to accurately determine worker registration and role
            final proProf = await FirebaseMetricsService().getProfessionalProfile(user.uid);
            final profile = await FirebaseMetricsService().getUserProfile(user.uid);

            UserRole restoredRole = UserRole.customer;
            final savedRoleStr = await SessionPersistenceService.instance.getUserRole();
            if (_selectedInitialRole == UserRole.professional || _userRole == UserRole.professional || savedRoleStr == 'professional' || savedRoleStr == 'worker') {
              restoredRole = UserRole.professional;
            } else if (profile != null && (profile['role'] == 'worker' || profile['role'] == 'professional')) {
              restoredRole = UserRole.professional;
            } else if (proProf != null) {
              restoredRole = UserRole.professional;
            }

            bool isWorkerReg = false;
            String vStatus = 'verified';
            if (proProf != null) {
              isWorkerReg = proProf['isWorkerRegistered'] == true || proProf['onboardingCompleted'] == true || proProf['profileCompleted'] == true;
              vStatus = proProf['verificationStatus']?.toString() ?? (proProf['isVerified'] == true ? 'verified' : 'under_review');
              await SessionPersistenceService.instance.saveWorkerRegistrationState(user.uid, isWorkerReg);
              await SessionPersistenceService.instance.saveVerificationStatusLocally(user.uid, vStatus);
            } else {
              isWorkerReg = await SessionPersistenceService.instance.getWorkerRegistrationState(user.uid);
              final statusMap = await SessionPersistenceService.instance.getVerificationStatusLocally(user.uid);
              vStatus = statusMap['status'] ?? 'verified';
            }

            final savedTab = await SessionPersistenceService.instance.getCurrentTab();

            // Log auto session restore metric
            await FirebaseMetricsService().recordUserLogin(
              email: user.email ?? 'user@localpro.com',
              role: restoredRole == UserRole.professional ? 'worker' : 'customer',
              userId: user.uid,
              name: user.displayName,
              loginType: 'auto_session_restore',
            );

            // Save user session persistence metadata
            await SessionPersistenceService.instance.saveIsLoggedIn(true);
            await SessionPersistenceService.instance.saveLastUserId(user.uid);
            await SessionPersistenceService.instance.saveHasSeenSplash(true);
            await SessionPersistenceService.instance.saveUserRole(restoredRole == UserRole.professional ? 'professional' : 'customer');

            if (mounted) {
              setState(() {
                _isLoggedIn = true;
                _userRole = restoredRole;
                _isWorkerRegistered = isWorkerReg;
                _verificationStatus = vStatus;
                _proProfile = proProf;
                _currentTab = savedTab;
                _showSplash = false;
                _showDescriptiveScreen = false;
              });
            }
          } else {
            // Check if passwordless OTP login session is saved locally
            final isLoggedInSaved = await SessionPersistenceService.instance.getIsLoggedIn();
            final lastUserId = await SessionPersistenceService.instance.getLastUserId();
            bool isWorkerReg = false;
            String vStatus = 'verified';
            Map<String, dynamic>? proProf;
            if (lastUserId != null && lastUserId.isNotEmpty) {
              proProf = await FirebaseMetricsService().getProfessionalProfile(lastUserId);
              if (proProf != null) {
                isWorkerReg = proProf['isWorkerRegistered'] == true || proProf['onboardingCompleted'] == true || proProf['profileCompleted'] == true;
                vStatus = proProf['verificationStatus']?.toString() ?? 'verified';
              } else {
                isWorkerReg = await SessionPersistenceService.instance.getWorkerRegistrationState(lastUserId);
                final statusMap = await SessionPersistenceService.instance.getVerificationStatusLocally(lastUserId);
                vStatus = statusMap['status'] ?? 'verified';
              }
            }

            if (mounted) {
              setState(() {
                if (isLoggedInSaved && lastUserId != null && lastUserId.isNotEmpty) {
                  _isLoggedIn = true;
                  _isWorkerRegistered = isWorkerReg;
                  _verificationStatus = vStatus;
                  _proProfile = proProf;
                  _showSplash = false;
                  _showDescriptiveScreen = false;
                } else {
                  _isLoggedIn = false;
                }
              });
            }
          }
        }, onError: (err) {
          debugPrint('Auth state listener error: $err');
        });
      }
    } catch (e) {
      debugPrint('Auth listener init error: $e');
    }
  }

  void _onLoginSuccess(UserRole role) async {
    String uid = await SessionPersistenceService.instance.getLastUserId() ?? '';
    if (Firebase.apps.isNotEmpty) {
      uid = FirebaseAuth.instance.currentUser?.uid ?? uid;
    }

    await SessionPersistenceService.instance.saveIsLoggedIn(true);
    await SessionPersistenceService.instance.saveUserRole(role == UserRole.professional ? 'professional' : 'customer');
    if (uid.isNotEmpty) {
      await SessionPersistenceService.instance.saveLastUserId(uid);
    }

    bool isWorkerReg = false;
    String vStatus = 'verified';
    Map<String, dynamic>? proProf;
    if (uid.isNotEmpty) {
      proProf = await FirebaseMetricsService().getProfessionalProfile(uid);
      if (proProf != null) {
        isWorkerReg = proProf['isWorkerRegistered'] == true || proProf['onboardingCompleted'] == true || proProf['profileCompleted'] == true;
        vStatus = proProf['verificationStatus']?.toString() ?? (proProf['isVerified'] == true ? 'verified' : 'under_review');
        await SessionPersistenceService.instance.saveWorkerRegistrationState(uid, isWorkerReg);
      } else {
        isWorkerReg = await SessionPersistenceService.instance.getWorkerRegistrationState(uid);
        final statusMap = await SessionPersistenceService.instance.getVerificationStatusLocally(uid);
        vStatus = statusMap['status'] ?? 'verified';
      }
    }

    setState(() {
      _isLoggedIn = true;
      _userRole = role;
      _isWorkerRegistered = isWorkerReg;
      _verificationStatus = vStatus;
      _proProfile = proProf;
      _currentTab = 0;
      _showSplash = false;
      _showDescriptiveScreen = false;
    });
  }

  void _onSwitchRole(UserRole newRole, int tab) async {
    String uid = await SessionPersistenceService.instance.getLastUserId() ?? '';
    if (Firebase.apps.isNotEmpty) {
      uid = FirebaseAuth.instance.currentUser?.uid ?? uid;
    }
    bool isWorkerReg = false;
    String vStatus = 'verified';
    Map<String, dynamic>? proProf;
    if (uid.isNotEmpty) {
      proProf = await FirebaseMetricsService().getProfessionalProfile(uid);
      if (proProf != null) {
        isWorkerReg = proProf['isWorkerRegistered'] == true || proProf['onboardingCompleted'] == true || proProf['profileCompleted'] == true;
        vStatus = proProf['verificationStatus']?.toString() ?? 'verified';
      } else {
        isWorkerReg = await SessionPersistenceService.instance.getWorkerRegistrationState(uid);
      }
    }

    await SessionPersistenceService.instance.saveUserRole(newRole == UserRole.professional ? 'professional' : 'customer');
    await SessionPersistenceService.instance.saveCurrentTab(tab);

    setState(() {
      _userRole = newRole;
      _isWorkerRegistered = isWorkerReg;
      _verificationStatus = vStatus;
      _proProfile = proProf;
      _currentTab = tab;
    });
  }

  void _onLogout() async {
    try {
      if (Firebase.apps.isNotEmpty) {
        final uid = FirebaseAuth.instance.currentUser?.uid;
        if (uid != null && uid.isNotEmpty) {
          await FirebaseMetricsService().updateWorkerAvailability(workerId: uid, isAvailable: false);
        }
        await FirebaseAuth.instance.signOut();
      }
    } catch (_) {}

    await SessionPersistenceService.instance.clearSessionData();

    setState(() {
      _isLoggedIn = false;
      _selectedInitialRole = null;
      _userRole = UserRole.customer;
      _currentTab = 0;
      _showSplash = false;
      _showDescriptiveScreen = false;
      _showRegisterScreen = false;
    });
  }

  void _onTabSelected(int index) {
    setState(() {
      _currentTab = index;
    });
    SessionPersistenceService.instance.saveCurrentTab(index);
  }

  @override
  Widget build(BuildContext context) {
    // 1. Branding Animated Logo Splash Screen on App Launch
    if (_showSplash) {
      return AppSplashScreen(
        onFinish: () {
          SessionPersistenceService.instance.saveHasSeenSplash(true);
          setState(() => _showSplash = false);
        },
      );
    }

    // 2. App Descriptive Screen right after Splash Screen
    if (_showDescriptiveScreen) {
      return LogoSplashScreen(
        onFinish: () {
          SessionPersistenceService.instance.saveHasSeenSplash(true);
          setState(() => _showDescriptiveScreen = false);
        },
      );
    }

    // 2. Auth Guard & Screens
    if (!_isLoggedIn) {
      if (_selectedInitialRole == null) {
        return RoleSelectionScreen(
          onSelectRole: (role) {
            SessionPersistenceService.instance.saveUserRole(role == UserRole.professional ? 'professional' : 'customer');
            setState(() {
              _selectedInitialRole = role;
              _userRole = role;
            });
          },
        );
      }

      if (_showRegisterScreen) {
        return RegisterScreen(
          initialRole: _selectedInitialRole!,
          onRegisterSuccess: _onLoginSuccess,
          onGoToLogin: () => setState(() => _showRegisterScreen = false),
          onBackToRoleSelection: () => setState(() => _selectedInitialRole = null),
        );
      }

      return LoginScreen(
        initialRole: _selectedInitialRole!,
        onLoginSuccess: _onLoginSuccess,
        onShowSplash: () => setState(() => _showSplash = true),
        onGoToRegister: () => setState(() => _showRegisterScreen = true),
        onBackToRoleSelection: () => setState(() => _selectedInitialRole = null),
      );
    }

    // 3. Worker / Professional Portal
    if (_userRole == UserRole.professional) {
      if (!_isWorkerRegistered) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('Worker Registration', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
            actions: [
              IconButton(
                icon: const Icon(Icons.logout, color: LocalProColors.error),
                tooltip: 'Logout',
                onPressed: _onLogout,
              ),
            ],
          ),
          body: WorkerOnboardingWizard(
            onCompleted: () async {
              String uid = await SessionPersistenceService.instance.getLastUserId() ?? 'w_123';
              if (Firebase.apps.isNotEmpty) {
                uid = FirebaseAuth.instance.currentUser?.uid ?? uid;
              }
              await SessionPersistenceService.instance.saveWorkerRegistrationState(uid, true);
              await SessionPersistenceService.instance.saveVerificationStatusLocally(uid, 'verified');
              final updatedPro = await FirebaseMetricsService().getProfessionalProfile(uid);
              if (mounted) {
                setState(() {
                  _isWorkerRegistered = true;
                  _verificationStatus = 'verified';
                  _proProfile = updatedPro;
                  _currentTab = 0;
                });
              }
            },
          ),
        );
      }

      if (_verificationStatus == 'under_review' || _verificationStatus == 'submitted' || _verificationStatus == 'rejected') {
        return WorkerVerificationStatusScreen(
          initialProfile: _proProfile,
          onRefresh: () async {
            String uid = await SessionPersistenceService.instance.getLastUserId() ?? '';
            if (Firebase.apps.isNotEmpty) {
              uid = FirebaseAuth.instance.currentUser?.uid ?? uid;
            }
            if (uid.isNotEmpty) {
              final latest = await FirebaseMetricsService().getProfessionalProfile(uid);
              if (latest != null && mounted) {
                setState(() {
                  _proProfile = latest;
                  _verificationStatus = latest['verificationStatus']?.toString() ?? 'under_review';
                });
              }
            }
          },
          onLogout: _onLogout,
        );
      }

      final safeWorkerTab = _currentTab.clamp(0, 1);
      return Scaffold(
        body: IndexedStack(
          index: safeWorkerTab,
          children: [
            const WorkerDashboardScreen(),
            WorkerProfileScreen(
              onLogout: _onLogout,
            ),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: safeWorkerTab,
          onDestinationSelected: _onTabSelected,
          destinations: const [
            NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: 'Dashboard'),
            NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profile'),
          ],
        ),
      );
    }

    // 4. Customer Portal
    final safeCustomerTab = _currentTab.clamp(0, 4);
    return Scaffold(
      body: IndexedStack(
        index: safeCustomerTab,
        children: [
          CustomerHomeScreen(
            onOpenProfile: () => _onTabSelected(4),
          ),
          const BestMatchesScreen(category: 'All'),
          const AiProblemDescriptionScreen(),
          const MessagesScreen(),
          ProfileScreen(
            onSwitchRole: () => _onSwitchRole(UserRole.professional, 0),
            onLogout: _onLogout,
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: safeCustomerTab,
        onDestinationSelected: _onTabSelected,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.calendar_today_outlined), selectedIcon: Icon(Icons.calendar_today), label: 'Bookings'),
          NavigationDestination(
            icon: Icon(Icons.auto_awesome_outlined, color: Color(0xFF0B1953)),
            selectedIcon: Icon(Icons.auto_awesome, color: Color(0xFF0B1953)),
            label: 'AI Help',
          ),
          NavigationDestination(icon: Icon(Icons.chat_bubble_outline), selectedIcon: Icon(Icons.chat_bubble), label: 'Messages'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
      floatingActionButton: FloatingActionButton.small(
        backgroundColor: Colors.white,
        tooltip: 'Logout',
        onPressed: _onLogout,
        child: const Icon(Icons.logout, color: LocalProColors.error, size: 20),
      ),
    );
  }
}
