// Visual verification captures for the full-screen Discover redesign.
//
// Renders the production DiscoverScreen (real widgets, synthetic fixture
// state + local fixture photos, following tool/readme_capture) at phone
// sizes and writes PNGs to tool/discover_capture_out/ for inspection.
// Not part of the shipped app and not collected by `flutter test`
// (which only runs test/).
//
//   flutter test tool/discover_redesign_capture_test.dart --update-goldens

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weekend/features/discovery/discover_screen.dart';
import 'package:weekend/models/models.dart';
import 'package:weekend/providers/feature_providers.dart';
import 'package:weekend/providers/weekend_provider.dart';
import 'package:weekend/repositories/date_ideas_repository.dart';
import 'package:weekend/repositories/discovery_repository.dart';
import 'package:weekend/repositories/match_repository.dart';
import 'package:weekend/repositories/message_repository.dart';
import 'package:weekend/repositories/plan_repository.dart';
import 'package:weekend/repositories/profile_repository.dart';
import 'package:weekend/repositories/safety_repository.dart';
import 'package:weekend/theme/app_theme.dart';
import 'package:weekend/widgets/weekend_design_system.dart';

import 'readme_capture/fixtures.dart';

class _FakeNotifier extends WeekendNotifier {
  _FakeNotifier(WeekendState state)
    : super(
        discoveryRepository: DiscoveryRepository(),
        profileRepository: ProfileRepository(),
        matchRepository: MatchRepository(),
        messageRepository: MessageRepository(),
        planRepository: PlanRepository(),
        safetyRepository: SafetyRepository(),
        dateIdeasRepository: DateIdeasRepository(),
        initialState: state,
      );

  @override
  Future<void> loadDiscoveryProfiles() async {}
  @override
  Future<void> loadMatches() async {}
  @override
  Future<void> loadPlans() async {}

  /// Sets the celebration the way a mutual-like response does, so the
  /// match dialog capture exercises the real listener path.
  void celebrate(UserProfile matched) {
    state = state.copyWith(recentMatchCelebration: matched);
  }
}

class _FakeSurgeNotifier extends SurgeNotifier {
  _FakeSurgeNotifier() {
    state = const SurgeState(active: false);
  }
}

// Same listen-in-build workaround as tool/readme_capture.
class _CaptureElement extends ConsumerStatefulElement {
  _CaptureElement(super.widget);

  final List<ProviderSubscription<Object?>> _captureSubscriptions = [];

  @override
  bool get debugDoingBuild => true;

  @override
  void listen<T>(
    ProviderListenable<T> provider,
    void Function(T? previous, T value) listener, {
    void Function(Object error, StackTrace stackTrace)? onError,
  }) {
    final container = ProviderScope.containerOf(this, listen: false);
    _captureSubscriptions.add(
      container.listen<T>(provider, listener, onError: onError),
    );
  }

  @override
  void unmount() {
    for (final subscription in _captureSubscriptions) {
      subscription.close();
    }
    _captureSubscriptions.clear();
    super.unmount();
  }
}

class _CaptureDiscoverScreen extends DiscoverScreen {
  const _CaptureDiscoverScreen();

  @override
  ConsumerStatefulElement createElement() => _CaptureElement(this);
}

void _mockPathProvider() {
  final directory = Directory.systemTemp.createTempSync('weekend_capture');
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (call) async => directory.path,
      );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    HttpOverrides.global = null;
    _mockPathProvider();
    Directory(
      '${Directory.current.path}${Platform.pathSeparator}tool'
      '${Platform.pathSeparator}discover_capture_out',
    ).createSync(recursive: true);
  });

  Future<void> settleLoaded(WidgetTester tester) async {
    for (var round = 0; round < 14; round++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      if (find.byIcon(Icons.image_outlined).evaluate().isEmpty) break;
    }
  }

  Future<void> settle(WidgetTester tester) async {
    for (var round = 0; round < 5; round++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
    }
  }

  Future<void> finish(WidgetTester tester, FixtureServer server) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pump(const Duration(seconds: 20));
    await tester.runAsync(() => server.close());
  }

  Widget host(WeekendState state, {_FakeNotifier? notifier}) {
    return ProviderScope(
      overrides: [
        weekendProvider.overrideWith((ref) => notifier ?? _FakeNotifier(state)),
        surgeProvider.overrideWith((ref) => _FakeSurgeNotifier()),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.darkTheme,
        home: WeekendAtmosphere(
          child: Scaffold(body: _CaptureDiscoverScreen()),
        ),
      ),
    );
  }

  Future<FixtureServer> startServer(WidgetTester tester) async {
    late FixtureServer server;
    await tester.runAsync(() async {
      // Ephemeral port: a failed earlier capture must not strand the bind.
      server = await FixtureServer.start(port: 0);
    });
    return server;
  }

  Future<void> prepare(WidgetTester tester, List<String> imageUrls) async {
    await tester.runAsync(loadRealFonts);
    await tester.pumpWidget(const SizedBox.shrink());
    final context = tester.element(find.byType(SizedBox));
    await tester.runAsync(() => precacheFixtures(context, imageUrls));
  }

  WeekendState deckState(String base) => WeekendState(
    currentUser: demoCurrentUser(photos: ['$base/avatar_ar.png']),
    deckProfiles: [
      demoProfile(0, photos: ['$base/card_sc.png']),
      demoProfile(1, photos: ['$base/card_np.png']),
      demoProfile(
        2,
        photos: ['$base/card_dr.png', '$base/card_np.png', '$base/card_sc.png'],
      ),
    ],
    referralData: const ReferralData(code: 'WEEKEND-ALEX'),
    selectedMode: DiscoveryMode.forYou,
    locationPreferences: const LocationPreferences(discoveryRadiusKm: 25),
  );

  const out = 'discover_capture_out';

  testWidgets('deck first photo 412x915', (tester) async {
    tester.view.physicalSize = const Size(412 * 3, 915 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final server = await startServer(tester);
    final base = server.baseUrl;
    await prepare(tester, [
      '$base/card_dr.png',
      '$base/card_np.png',
      '$base/card_sc.png',
    ]);

    await tester.pumpWidget(host(deckState(base)));
    await settleLoaded(tester);
    expect(tester.takeException(), isNull);

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('$out/deck_first.png'),
    );
    await finish(tester, server);
  });

  testWidgets('deck second photo after right-third tap', (tester) async {
    tester.view.physicalSize = const Size(412 * 3, 915 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final server = await startServer(tester);
    final base = server.baseUrl;
    await prepare(tester, [
      '$base/card_dr.png',
      '$base/card_np.png',
      '$base/card_sc.png',
    ]);

    await tester.pumpWidget(host(deckState(base)));
    await settleLoaded(tester);

    await tester.tapAt(const Offset(370, 300));
    await settleLoaded(tester);
    expect(find.text('2 / 3'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('$out/deck_second_photo.png'),
    );
    await finish(tester, server);
  });

  testWidgets('deck small 320x568', (tester) async {
    tester.view.physicalSize = const Size(320 * 2, 568 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final server = await startServer(tester);
    final base = server.baseUrl;
    await prepare(tester, [
      '$base/card_dr.png',
      '$base/card_np.png',
      '$base/card_sc.png',
    ]);

    await tester.pumpWidget(host(deckState(base)));
    await settleLoaded(tester);
    expect(tester.takeException(), isNull);

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('$out/deck_small_320x568.png'),
    );
    await finish(tester, server);
  });

  testWidgets('filter sheet', (tester) async {
    tester.view.physicalSize = const Size(412 * 3, 915 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final server = await startServer(tester);
    final base = server.baseUrl;
    await prepare(tester, [
      '$base/card_dr.png',
      '$base/card_np.png',
      '$base/card_sc.png',
    ]);

    await tester.pumpWidget(host(deckState(base)));
    await settleLoaded(tester);

    await tester.tap(find.byIcon(Icons.tune_rounded));
    await settle(tester);
    expect(find.text('Discovery Filters'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('$out/filter_sheet.png'),
    );
    await finish(tester, server);
  });

  testWidgets('profile detail sheet', (tester) async {
    tester.view.physicalSize = const Size(412 * 3, 915 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final server = await startServer(tester);
    final base = server.baseUrl;
    await prepare(tester, [
      '$base/card_dr.png',
      '$base/card_np.png',
      '$base/card_sc.png',
    ]);

    await tester.pumpWidget(host(deckState(base)));
    await settleLoaded(tester);

    await tester.tapAt(const Offset(206, 450));
    await settleLoaded(tester);
    expect(tester.takeException(), isNull);

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('$out/profile_sheet.png'),
    );
    await finish(tester, server);
  });

  testWidgets('empty state', (tester) async {
    tester.view.physicalSize = const Size(412 * 3, 915 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final server = await startServer(tester);
    await tester.runAsync(loadRealFonts);

    final state = WeekendState(
      currentUser: demoCurrentUser(),
      referralData: const ReferralData(code: 'WEEKEND-ALEX'),
      selectedMode: DiscoveryMode.forYou,
    );
    await tester.pumpWidget(host(state));
    await settle(tester);
    expect(find.text('No profiles right now'), findsOneWidget);

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('$out/empty.png'),
    );
    await finish(tester, server);
  });

  testWidgets('loading state', (tester) async {
    tester.view.physicalSize = const Size(412 * 3, 915 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final server = await startServer(tester);
    await tester.runAsync(loadRealFonts);

    final state = WeekendState(
      currentUser: demoCurrentUser(),
      referralData: const ReferralData(code: 'WEEKEND-ALEX'),
      selectedMode: DiscoveryMode.forYou,
      isLoadingDiscovery: true,
    );
    await tester.pumpWidget(host(state));
    await settle(tester);
    expect(find.text('Loading profiles…'), findsOneWidget);

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('$out/loading.png'),
    );
    await finish(tester, server);
  });

  testWidgets('like action mid-swipe', (tester) async {
    tester.view.physicalSize = const Size(412 * 3, 915 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final server = await startServer(tester);
    final base = server.baseUrl;
    await prepare(tester, [
      '$base/card_dr.png',
      '$base/card_np.png',
      '$base/card_sc.png',
    ]);

    await tester.pumpWidget(host(deckState(base)));
    await settleLoaded(tester);

    await tester.tap(find.byIcon(Icons.favorite_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 45));

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('$out/like_action.png'),
    );
    await finish(tester, server);
  });

  testWidgets('pass action mid-swipe', (tester) async {
    tester.view.physicalSize = const Size(412 * 3, 915 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final server = await startServer(tester);
    final base = server.baseUrl;
    await prepare(tester, [
      '$base/card_dr.png',
      '$base/card_np.png',
      '$base/card_sc.png',
    ]);

    await tester.pumpWidget(host(deckState(base)));
    await settleLoaded(tester);

    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 45));

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('$out/pass_action.png'),
    );
    await finish(tester, server);
  });

  testWidgets('mutual match celebration', (tester) async {
    tester.view.physicalSize = const Size(412 * 3, 915 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final server = await startServer(tester);
    final base = server.baseUrl;
    await prepare(tester, [
      '$base/card_dr.png',
      '$base/card_np.png',
      '$base/card_sc.png',
      '$base/avatar_ar.png',
    ]);

    final notifier = _FakeNotifier(deckState(base));
    await tester.pumpWidget(host(deckState(base), notifier: notifier));
    await settleLoaded(tester);

    notifier.celebrate(demoProfile(2, photos: ['$base/card_dr.png']));
    await settle(tester);
    expect(tester.takeException(), isNull);

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('$out/match_celebration.png'),
    );
    await finish(tester, server);
  });

  testWidgets('error state', (tester) async {
    tester.view.physicalSize = const Size(412 * 3, 915 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final server = await startServer(tester);
    await tester.runAsync(loadRealFonts);

    final state = WeekendState(
      currentUser: demoCurrentUser(),
      referralData: const ReferralData(code: 'WEEKEND-ALEX'),
      selectedMode: DiscoveryMode.forYou,
      discoveryError: 'Profiles could not be loaded. Check your connection.',
    );
    await tester.pumpWidget(host(state));
    await settle(tester);

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('$out/error.png'),
    );
    await finish(tester, server);
  });
}
