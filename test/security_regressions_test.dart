import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:weekend/repositories/message_repository.dart';
import 'package:weekend/repositories/profile_repository.dart';

/// Regressions for the 2026-12 master security audit (Flutter layer):
/// fabricated message success, header-only "image" uploads, and
/// WebP-labelled-as-JPEG uploads.
void main() {
  group('MessageRepository.sendMessage', () {
    final repo = MessageRepository();

    test('rejects empty text', () async {
      expect(
        () => repo.sendMessage('match-1', '   '),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('rejects overlong text', () async {
      expect(
        () => repo.sendMessage('match-1', 'a' * 2001),
        throwsA(isA<ArgumentError>()),
      );
    });

    test(
      'REGRESSION: without a backend it throws instead of fabricating a '
      'delivered msg_... row',
      () async {
        // No dart-defines in the test environment, so no client exists.
        expect(
          () => repo.sendMessage('match-1', 'hello'),
          throwsA(isA<StateError>()),
        );
      },
    );
  });

  group('ProfileRepository.normalizeImageForUpload', () {
    test('REGRESSION: JPEG magic bytes followed by garbage are rejected', () {
      final polyglot = Uint8List.fromList([
        0xFF, 0xD8, 0xFF, 0xE0, // JPEG SOI + APP0 header
        ...List<int>.filled(64, 0x41),
      ]);
      expect(
        () => ProfileRepository.normalizeImageForUpload(polyglot),
        throwsA(isA<FormatException>()),
      );
    });

    test('a real PNG is re-encoded as JPEG bytes', () {
      final image = img.Image(width: 4, height: 4);
      img.fill(image, color: img.ColorRgb8(10, 20, 30));
      final png = Uint8List.fromList(img.encodePng(image));

      final normalized = ProfileRepository.normalizeImageForUpload(png);

      expect(normalized[0], 0xFF);
      expect(normalized[1], 0xD8);
      expect(img.decodeImage(normalized), isNotNull);
    });

    test('oversized dimensions are rejected', () {
      final image = img.Image(width: 8001, height: 2);
      final jpeg = Uint8List.fromList(img.encodeJpg(image));
      expect(
        () => ProfileRepository.normalizeImageForUpload(jpeg),
        throwsA(isA<FormatException>()),
      );
    });
  });
}
