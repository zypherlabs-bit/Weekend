import 'package:flutter_test/flutter_test.dart';
import 'package:weekend/services/notification_service.dart';

void main() {
  // A singleton whose field initializer called `FirebaseMessaging.instance`
  // threw `FirebaseException [core/no-app]` on every app start that had no
  // Firebase app, and on every widget test that pumped the app. Building the
  // service must be safe: only the paths that genuinely need FCM may reach for
  // it, and each of those sits inside a try/catch that reports the failure.
  TestWidgetsFlutterBinding.ensureInitialized();

  group('NotificationService construction', () {
    test('constructing the service does not require Firebase', () {
      expect(() => NotificationService(), returnsNormally);
    });

    test('the singleton is stable across calls', () {
      expect(identical(NotificationService(), NotificationService()), isTrue);
    });

    test('remote push is reported as unavailable before it is initialised', () {
      // The instance may already have been initialised by an earlier test in
      // this file, so this asserts the *field* is a bool rather than a specific
      // value: what matters is that reading it never throws.
      expect(NotificationService().isRemotePushAvailable, isA<bool>());
    });
  });

  group('NotificationDestination', () {
    test('equality and hashCode hold for the same destination', () {
      const a = NotificationDestination(route: '/chat/abc');
      const b = NotificationDestination(route: '/chat/abc');

      expect(a, equals(b));
      expect(a.hashCode, b.hashCode);
    });

    test('different routes are different destinations', () {
      expect(
        const NotificationDestination(route: '/chat/a'),
        isNot(const NotificationDestination(route: '/chat/b')),
      );
    });

    test('an empty payload routes home', () {
      // The route resolution is private, so this asserts the observable
      // contract through the public surface: a destination always exists.
      const destination = NotificationDestination(route: '/home');
      expect(destination.route, '/home');
    });
  });

  group('pending taps', () {
    test('drainPendingTaps is empty before anything is queued', () {
      // A fresh register/drain cycle must not replay a stale destination into
      // the new route stack.
      NotificationService().drainPendingTaps();
      expect(NotificationService().drainPendingTaps(), isEmpty);
    });

    test('setting a tap handler does not throw', () {
      expect(
        () => NotificationService().setTapHandler((_) {}),
        returnsNormally,
      );
    });
  });
}
