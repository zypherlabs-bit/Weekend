import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:weekend/repositories/auth_repository.dart';
import 'package:weekend/services/trusted_device_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // In-memory stand-in for flutter_secure_storage.
  final storage = <String, String>{};
  const channel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');

  setUp(() {
    storage.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          final args = call.arguments as Map<dynamic, dynamic>?;
          final key = args?['key'] as String?;
          switch (call.method) {
            case 'read':
              return storage[key];
            case 'write':
              storage[key!] = args!['value'] as String;
              return null;
            case 'delete':
              storage.remove(key);
              return null;
            case 'containsKey':
              return storage.containsKey(key);
            case 'readAll':
              return storage;
            case 'deleteAll':
              storage.clear();
              return null;
            default:
              return null;
          }
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  group('TrustedDeviceService key generation', () {
    test('generates distinct 256-bit base64 keys', () {
      final a = TrustedDeviceService.generateDeviceKey();
      final b = TrustedDeviceService.generateDeviceKey();
      expect(base64Decode(a), hasLength(32));
      expect(a, isNot(b));
    });

    test('fingerprint is stable for the same input (metadata only)', () {
      expect(
        TrustedDeviceService.deviceFingerprint('My phone'),
        TrustedDeviceService.deviceFingerprint('My phone'),
      );
      expect(
        TrustedDeviceService.deviceFingerprint('My phone'),
        isNot(TrustedDeviceService.deviceFingerprint('Other phone')),
      );
    });
  });

  group('approval payload', () {
    const deviceId = '11111111-2222-3333-4444-555555555555';
    final device = TrustedDevice(
      id: deviceId,
      deviceName: 'My phone',
      deviceFingerprint: 'fp',
      registeredAt: DateTime(2026),
      expiresAt: DateTime.now().add(const Duration(days: 30)),
      isActive: true,
    );

    test('approveChallenge signs with the stored on-device key', () async {
      final key = TrustedDeviceService.generateDeviceKey();
      storage['td_key_$deviceId'] = key;

      final payload = await TrustedDeviceService.approveChallenge(
        'challenge-abc',
        [device],
      );
      expect(payload, isNotNull);

      final approval = TrustedDeviceService.parseApproval(payload!);
      expect(approval, isNotNull);
      expect(approval!.deviceId, deviceId);

      // Independently recompute the expected HMAC signature.
      final expected = base64Encode(
        Hmac(
          sha256,
          utf8.encode(key),
        ).convert(utf8.encode('challenge-abc:${approval.timestamp}')).bytes,
      );
      expect(approval.signature, expected);
    });

    test('no stored key -> cannot approve (returns null)', () async {
      final payload = await TrustedDeviceService.approveChallenge(
        'challenge-abc',
        [device],
      );
      expect(payload, isNull);
    });

    test('parseApproval rejects malformed payloads', () {
      expect(TrustedDeviceService.parseApproval(''), isNull);
      expect(TrustedDeviceService.parseApproval('onlyonepart'), isNull);
      expect(TrustedDeviceService.parseApproval('a:b:c'), isNull);
      expect(TrustedDeviceService.parseApproval('a:123:'), isNull);
      expect(TrustedDeviceService.parseApproval(':123:sig'), isNull);
      expect(
        TrustedDeviceService.parseApproval('dev:1725000000000:c2ln'),
        isNotNull,
      );
    });
  });
}
