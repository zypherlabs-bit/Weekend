import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weekend/core/widgets/molecules/profile_viewer_sheet.dart';
import 'package:weekend/models/models.dart';

UserProfile _testProfile({List<String> photos = const []}) {
  return UserProfile(
    id: 'user_1',
    name: 'Alex',
    age: 26,
    gender: 'Male',
    photos: photos,
    city: 'Springfield',
  );
}

Future<void> _pumpSheet(
  WidgetTester tester,
  UserProfile profile, {
  int initialIndex = 0,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: ProfileViewerSheet(profile: profile, initialIndex: initialIndex),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  group('ProfileViewerSheet', () {
    testWidgets('renders without error and omits gallery for zero photos', (
      tester,
    ) async {
      await _pumpSheet(tester, _testProfile());

      expect(tester.takeException(), isNull);
      expect(find.byType(PageView), findsNothing);
      expect(find.byType(CachedNetworkImage), findsNothing);
      expect(find.text('Alex'), findsOneWidget);
    });

    testWidgets('renders a single photo without a page indicator', (
      tester,
    ) async {
      const singlePhoto = 'https://example.com/photo1.jpg';
      await _pumpSheet(tester, _testProfile(photos: [singlePhoto]));

      expect(tester.takeException(), isNull);
      expect(find.byType(PageView), findsOneWidget);
      final image = tester.widget<CachedNetworkImage>(
        find.byType(CachedNetworkImage),
      );
      expect(image.imageUrl, singlePhoto);
      expect(find.text('1 / 1'), findsNothing);
    });

    testWidgets('clamps an out-of-range initialIndex for a single photo', (
      tester,
    ) async {
      const singlePhoto = 'https://example.com/photo1.jpg';
      await _pumpSheet(
        tester,
        _testProfile(photos: [singlePhoto]),
        initialIndex: 4,
      );

      expect(tester.takeException(), isNull);
      expect(find.byType(PageView), findsOneWidget);
      final image = tester.widget<CachedNetworkImage>(
        find.byType(CachedNetworkImage),
      );
      expect(image.imageUrl, singlePhoto);
    });

    testWidgets('renders multiple photos with indicator at initial index', (
      tester,
    ) async {
      await _pumpSheet(
        tester,
        _testProfile(
          photos: [
            'https://example.com/photo1.jpg',
            'https://example.com/photo2.jpg',
            'https://example.com/photo3.jpg',
          ],
        ),
        initialIndex: 1,
      );

      expect(tester.takeException(), isNull);
      expect(find.byType(PageView), findsOneWidget);
      expect(find.text('2 / 3'), findsOneWidget);
    });

    testWidgets('clamps a negative initialIndex to the first photo', (
      tester,
    ) async {
      await _pumpSheet(
        tester,
        _testProfile(
          photos: [
            'https://example.com/photo1.jpg',
            'https://example.com/photo2.jpg',
            'https://example.com/photo3.jpg',
          ],
        ),
        initialIndex: -5,
      );

      expect(tester.takeException(), isNull);
      expect(find.byType(PageView), findsOneWidget);
      expect(find.text('1 / 3'), findsOneWidget);
    });

    testWidgets(
      'clamps an initialIndex above the photo count to the last photo',
      (tester) async {
        await _pumpSheet(
          tester,
          _testProfile(
            photos: [
              'https://example.com/photo1.jpg',
              'https://example.com/photo2.jpg',
              'https://example.com/photo3.jpg',
            ],
          ),
          initialIndex: 99,
        );

        expect(tester.takeException(), isNull);
        expect(find.byType(PageView), findsOneWidget);
        expect(find.text('3 / 3'), findsOneWidget);
      },
    );

    testWidgets('handles empty photos with a negative initialIndex', (
      tester,
    ) async {
      await _pumpSheet(tester, _testProfile(), initialIndex: -3);

      expect(tester.takeException(), isNull);
      expect(find.byType(PageView), findsNothing);
      expect(find.text('Alex'), findsOneWidget);
    });

    testWidgets('handles empty photos with an out-of-range initialIndex', (
      tester,
    ) async {
      await _pumpSheet(tester, _testProfile(), initialIndex: 5);

      expect(tester.takeException(), isNull);
      expect(find.byType(PageView), findsNothing);
      expect(find.text('Alex'), findsOneWidget);
    });
  });
}
