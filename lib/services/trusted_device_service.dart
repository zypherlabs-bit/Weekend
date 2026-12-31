import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../repositories/auth_repository.dart';

/// On-device trusted-device cryptography.
///
/// Registration generates a fresh 256-bit device key with a CSPRNG, sends it
/// to the server ONCE over TLS (the server stores only a hash and an
/// AES-GCM-encrypted copy), and keeps the plaintext exclusively in secure
/// storage on this device, keyed by the server-issued device id.
///
/// Approval computes HMAC-SHA256(deviceKey, "challengeId:timestamp") for
/// a recovery challenge issued on another (locked-out) device. The result is
/// presented as the pasteable payload
/// `deviceId:timestampMs:signatureBase64` which the recovering device
/// submits to the backend for verification. Device names, fingerprints, IPs
/// and push tokens are never part of the proof — only possession of this key.
class TrustedDeviceService {
  TrustedDeviceService._();

  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );

  static String _keyFor(String deviceId) => 'td_key_$deviceId';

  /// Generate a new random 256-bit device key, base64-encoded (44 chars).
  static String generateDeviceKey() {
    final rng = Random.secure();
    final bytes = List<int>.generate(32, (_) => rng.nextInt(256));
    return base64Encode(bytes);
  }

  /// A stable, non-identifying fingerprint hash for display/metadata only.
  /// It is never used as proof of trust.
  static String deviceFingerprint(String deviceName) {
    final material =
        '${Platform.operatingSystem}|${Platform.operatingSystemVersion}|$deviceName';
    return sha256.convert(utf8.encode(material)).toString();
  }

  static String defaultDeviceName() {
    final os = Platform.operatingSystem;
    final pretty = os.isEmpty
        ? 'This device'
        : '${os[0].toUpperCase()}${os.substring(1)} device';
    return pretty;
  }

  /// Register this device and persist its key locally under the returned id.
  /// Returns null on failure (the repository result carries the reason).
  static Future<TrustedDeviceResult> registerThisDevice({
    required AuthRepository repo,
    required String deviceName,
  }) async {
    final key = generateDeviceKey();
    final result = await repo.registerTrustedDevice(
      deviceName: deviceName,
      deviceFingerprint: deviceFingerprint(deviceName),
      deviceKey: key,
    );
    if (result.success && result.deviceId != null) {
      await _storage.write(key: _keyFor(result.deviceId!), value: key);
    }
    return result;
  }

  /// Forget the locally stored key for [deviceId] (after server revocation).
  static Future<void> forgetKey(String deviceId) async {
    await _storage.delete(key: _keyFor(deviceId));
  }

  static Future<String?> loadKey(String deviceId) {
    return _storage.read(key: _keyFor(deviceId));
  }

  /// Build an approval payload for [challengeId] using the stored key of the
  /// first device in [devices] whose key is present on this device.
  ///
  /// Returns null when this physical device holds no key for any active
  /// trusted device — i.e. this device cannot approve recovery.
  static Future<String?> approveChallenge(
    String challengeId,
    List<TrustedDevice> devices,
  ) async {
    for (final device in devices) {
      if (!device.isActive || device.isExpired) continue;
      final key = await loadKey(device.id);
      if (key == null || key.isEmpty) continue;
      final timestampMs = DateTime.now().toUtc().millisecondsSinceEpoch;
      final timestamp = DateTime.fromMillisecondsSinceEpoch(
        timestampMs,
        isUtc: true,
      ).toIso8601String();
      final signature = _hmacSignature(key, '$challengeId:$timestamp');
      return '${device.id}:$timestampMs:$signature';
    }
    return null;
  }

  static String _hmacSignature(String deviceKey, String message) {
    final mac = Hmac(sha256, utf8.encode(deviceKey));
    return base64Encode(mac.convert(utf8.encode(message)).bytes);
  }

  /// Parse an approval payload produced by [approveChallenge].
  static TrustedDeviceApproval? parseApproval(String payload) {
    final parts = payload.trim().split(':');
    if (parts.length != 3) return null;
    final deviceId = parts[0].trim();
    final timestampMs = int.tryParse(parts[1].trim());
    final signature = parts[2].trim();
    if (deviceId.isEmpty || timestampMs == null || signature.isEmpty) {
      return null;
    }
    final timestamp = DateTime.fromMillisecondsSinceEpoch(
      timestampMs,
      isUtc: true,
    );
    return TrustedDeviceApproval(
      deviceId: deviceId,
      signature: signature,
      timestamp: timestamp.toIso8601String(),
    );
  }
}

/// A parsed trusted-device approval, ready to submit to the backend.
class TrustedDeviceApproval {
  final String deviceId;
  final String signature;

  /// ISO-8601 UTC timestamp string the signature was computed over.
  final String timestamp;

  const TrustedDeviceApproval({
    required this.deviceId,
    required this.signature,
    required this.timestamp,
  });
}
