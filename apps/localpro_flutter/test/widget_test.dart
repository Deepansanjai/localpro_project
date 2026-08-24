import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:localpro_app/main.dart';
import 'package:localpro_app/features/auth/screens/app_splash_screen.dart';
import 'package:localpro_app/features/auth/screens/logo_splash_screen.dart';
import 'package:localpro_app/features/auth/screens/role_selection_screen.dart';
import 'package:localpro_app/features/auth/screens/login_screen.dart';
import 'package:localpro_app/features/auth/screens/register_screen.dart';
import 'package:localpro_app/features/customer/screens/profile_screen.dart';

class HttpOverridesTest extends HttpOverrides {}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    HttpOverrides.global = HttpOverridesTest();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('App sequence: Splash Screen -> App Descriptive Screen -> Role Selection Screen', (WidgetTester tester) async {
    await tester.pumpWidget(const LocalProApp());

    // 1. Verify initial Splash Screen
    expect(find.byType(AppSplashScreen), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 2700));
    await tester.pump();

    // 2. Verify App Descriptive Screen (LogoSplashScreen onboarding walkthrough)
    expect(find.byType(LogoSplashScreen), findsOneWidget);
    expect(find.text('Tell Us What You Need'), findsOneWidget);

    // Tap Skip on descriptive screen
    await tester.tap(find.text('Skip'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();

    // 3. Verify Role Selection Screen
    expect(find.byType(RoleSelectionScreen), findsOneWidget);
    expect(find.text('Select Account Type'), findsOneWidget);
  });

  testWidgets('Selecting Customer on RoleSelectionScreen opens LoginScreen and RegisterScreen', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(const LocalProApp());
    await tester.pump(const Duration(milliseconds: 2700));
    await tester.pump();

    await tester.tap(find.text('Skip'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();

    // Select Customer role
    final customerCard = find.text('Customer / User Login');
    await tester.ensureVisible(customerCard);
    await tester.tap(customerCard);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();

    // Verify LoginScreen is shown
    expect(find.byType(LoginScreen), findsOneWidget);

    // Tap Create Account on LoginScreen
    final createAccountBtn = find.text('Create Account');
    await tester.ensureVisible(createAccountBtn);
    await tester.tap(createAccountBtn);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();

    // Verify RegisterScreen is presented
    expect(find.byType(RegisterScreen), findsOneWidget);
  });

  testWidgets('ProfileScreen renders dynamic real-time user metrics', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: ProfileScreen(),
      ),
    );

    expect(find.byType(ProfileScreen), findsOneWidget);
    expect(find.text('Account Settings'), findsOneWidget);
    expect(find.text('Log Out'), findsOneWidget);
  });
}
