import 'package:flutter_test/flutter_test.dart';
import 'package:weekend/config/legal_links.dart';

void main() {
  group('WeekendLegalLinks', () {
    test('all entries use the verified published pages', () {
      expect(WeekendLegalLinks.entries, hasLength(6));

      for (final entry in WeekendLegalLinks.entries) {
        final uri = Uri.parse(entry.url);
        expect(entry.label, isNotEmpty);
        expect(uri.scheme, 'https');
        expect(uri.host, 'zypherlabs-bit.github.io');
        expect(uri.path, startsWith('/Weekend/pages/'));
        expect(uri.path, endsWith('.html'));
      }
    });

    test('never points at the parked weekend.app domain', () {
      for (final entry in WeekendLegalLinks.entries) {
        expect(entry.url, isNot(contains('weekend.app')));
      }
    });

    test('exposes the pages Google Play requires in-app', () {
      final urls = WeekendLegalLinks.entries.map((e) => e.url).toList();
      expect(urls, contains(WeekendLegalLinks.privacyPolicy));
      expect(urls, contains(WeekendLegalLinks.accountDeletion));
      expect(urls, contains(WeekendLegalLinks.termsOfService));
    });
  });
}
