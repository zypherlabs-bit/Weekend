import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';

import 'package:weekend/features/auth/forgot_password_screen.dart';
import 'package:weekend/features/auth/new_password_screen.dart';
import 'package:weekend/features/auth/reset_password_screen.dart';
import 'package:weekend/features/auth/totp_recovery_screen.dart';
import 'package:weekend/features/auth/trusted_device_recovery_screen.dart';
import 'package:weekend/providers/auth_provider.dart';
import 'package:weekend/repositories/auth_repository.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

/// Minimal router mirroring the production recovery routes.
GoRouter _router(String initial) {
  return GoRouter(
    initialLocation: initial,
    routes: [
      GoRoute(
        path: '/forgot-password',
        builder: (_, _) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: '/recover/new-password',
        builder: (_, _) => const NewPasswordScreen(),
      ),
      GoRoute(
        path: '/auth',
        builder: (_, _) => const Scaffold(body: Text('sign-in')),
      ),
      GoRoute(
        path: '/recover/passkey',
        builder: (_, _) => const Scaffold(body: Text('passkey')),
      ),
      GoRoute(
        path: '/recover/trusted-device',
        builder: (_, _) => const TrustedDeviceRecoveryScreen(),
      ),
      GoRoute(
        path: '/recover/totp',
        builder: (_, _) => const TotpRecoveryScreen(),
      ),
      GoRoute(
        path: '/reset-password',
        builder: (_, _) => const ResetPasswordScreen(),
      ),
    ],
  );
}

Widget _app(MockAuthRepository repo, String initial) {
  return ProviderScope(
    overrides: [authRepositoryProvider.overrideWithValue(repo)],
    child: MaterialApp.router(routerConfig: _router(initial)),
  );
}

void main() {
  late MockAuthRepository repo;

  setUp(() {
    repo = MockAuthRepository();
    when(() => repo.signOut()).thenAnswer((_) async {});
  });

  testWidgets('forgot password shows all three recovery methods', (
    tester,
  ) async {
    await tester.pumpWidget(_app(repo, '/forgot-password'));
    await tester.pump();

    expect(find.text('Forgot your password?'), findsOneWidget);
    expect(find.text('Recover using Passkey'), findsOneWidget);
    expect(find.text('Approve from Trusted Device'), findsOneWidget);
    expect(find.text('Verify using Authenticator App'), findsOneWidget);
  });

  testWidgets('new password rejects a too-short password with server policy', (
    tester,
  ) async {
    await tester.pumpWidget(_app(repo, '/recover/new-password'));
    await tester.pump();

    // Without a backend-verified reset token the screen must not proceed.
    await tester.enterText(find.byType(TextFormField).first, 'Ab1!x');
    await tester.enterText(find.byType(TextFormField).last, 'Ab1!x');
    await tester.tap(find.text('Update password'));
    await tester.pump();

    expect(
      find.text('Password must be at least 10 characters'),
      findsOneWidget,
    );
  });

  testWidgets('new password reports mismatch and shows strength feedback', (
    tester,
  ) async {
    await tester.pumpWidget(_app(repo, '/recover/new-password'));
    await tester.pump();

    await tester.enterText(
      find.byType(TextFormField).first,
      'Correct-Horse9Battery',
    );
    await tester.pump();
    expect(find.textContaining('Password strength:'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).last, 'Different9!Pass');
    await tester.tap(find.text('Update password'));
    await tester.pump();

    expect(find.text('Passwords do not match'), findsOneWidget);
  });

  test('passwordStrengthOf follows the server password policy', () {
    // Weak: common password, short, and only two character classes.
    expect(passwordStrengthOf('password'), 0);
    expect(passwordStrengthOf(''), 0);
    expect(passwordStrengthOf('abcdefghij'), lessThan(3));
    // Strong: long with all four character classes.
    expect(
      passwordStrengthOf('Correct-Horse9Battery'),
      greaterThanOrEqualTo(3),
    );
  });

  test(
    'validateStrongPassword enforces consistent policy across reset flows',
    () {
      expect(validateStrongPassword(''), isNotNull);
      expect(validateStrongPassword('Ab1!short'), contains('10 characters'));
      expect(validateStrongPassword('password'), contains('10 characters'));
      expect(validateStrongPassword('alllowercaseonly'), contains('three of'));
      expect(validateStrongPassword('Correct-Horse9Battery'), isNull);
    },
  );

  testWidgets('reset password screen enforces 10-character strong policy', (
    tester,
  ) async {
    await tester.pumpWidget(_app(repo, '/reset-password'));
    await tester.pump();

    await tester.enterText(find.byType(TextFormField).first, 'Ab1!x');
    await tester.enterText(find.byType(TextFormField).last, 'Ab1!x');
    await tester.tap(find.text('Update password'));
    await tester.pump();

    expect(
      find.text('Password must be at least 10 characters'),
      findsOneWidget,
    );
  });

  testWidgets('totp screen strips non-digits without reversing input', (
    tester,
  ) async {
    await tester.pumpWidget(_app(repo, '/recover/totp'));
    await tester.pump();

    final field = find.byType(TextFormField);
    await tester.enterText(field, '12a34b56');
    await tester.pump();

    final editable = tester.widget<TextFormField>(field);
    expect(editable.controller?.text, '123456');
  });

  testWidgets('totp screen handles missing challengeId by returning to start', (
    tester,
  ) async {
    await tester.pumpWidget(_app(repo, '/recover/totp'));
    await tester.pump();

    await tester.enterText(find.byType(TextFormField), '123456');
    await tester.tap(find.text('Verify code'));
    await tester.pumpAndSettle();

    expect(find.text('Forgot your password?'), findsOneWidget);
  });

  testWidgets(
    'trusted device screen handles missing challengeId by returning to start',
    (tester) async {
      await tester.pumpWidget(_app(repo, '/recover/trusted-device'));
      await tester.pump();

      await tester.enterText(
        find.byType(TextFormField),
        'dev-1:1725000000000:c2ln',
      );
      await tester.tap(find.text('Submit approval'));
      await tester.pumpAndSettle();

      expect(find.text('Forgot your password?'), findsOneWidget);
    },
  );
}
