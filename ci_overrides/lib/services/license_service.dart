import 'dart:convert';
import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

class LicenseService {
  LicenseService._();
  static final LicenseService instance = LicenseService._();
  static const _storage = FlutterSecureStorage();
  static const _installKey = 'license_installation_id';
  static const _entitlementKey = 'license_entitlement';
  static const _apiKey = 'license_api_url';
  static const configuredApiUrl = String.fromEnvironment('LICENSE_API_URL');

  Future<String> getApiUrl() async {
    final saved = await _storage.read(key: _apiKey);
    return (saved?.isNotEmpty == true ? saved! : configuredApiUrl).replaceAll(RegExp(r'/+$'), '');
  }

  Future<void> setApiUrl(String value) async {
    final uri = Uri.tryParse(value.trim());
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      throw const FormatException('Use a valid HTTPS licensing API URL.');
    }
    await _storage.write(key: _apiKey, value: value.trim().replaceAll(RegExp(r'/+$'), ''));
  }

  Future<String> _installationId() async {
    var id = await _storage.read(key: _installKey);
    if (id != null && id.isNotEmpty) return id;
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    id = '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
    await _storage.write(key: _installKey, value: id);
    return id;
  }

  /// Stable app-installation ID used for one-device licensing; not a hardware serial.\n  Future<String> getDeviceId() => _installationId();\n\n  Future<bool> get hasEntitlement async => (await _storage.read(key: _entitlementKey))?.isNotEmpty == true;

  Future<String?> activate(String key) async {
    final base = await getApiUrl();
    if (base.isEmpty) throw Exception('Licensing server URL is not configured yet.');
    final response = await http.post(
      Uri.parse('$base/v1/activate'),
      headers: const {'content-type': 'application/json'},
      body: jsonEncode({'key': key.trim().toUpperCase(), 'installation_id': await _installationId(), 'app_version': '2.2.6'}),
    ).timeout(const Duration(seconds: 20));
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200 || data['ok'] != true) throw Exception(data['error'] ?? 'Activation failed.');
    final entitlement = data['entitlement'] as String?;
    if (entitlement == null || entitlement.isEmpty) throw Exception('Incomplete activation response.');
    await _storage.write(key: _entitlementKey, value: entitlement);
    return data['expires_at'] == null ? 'Activated · No expiry' : 'Activated · Expires ${DateTime.fromMillisecondsSinceEpoch((data['expires_at'] as num).toInt() * 1000).toLocal()}';
  }

  Future<bool> validate() async {
    final entitlement = await _storage.read(key: _entitlementKey);
    if (entitlement == null) return false;
    final base = await getApiUrl();
    if (base.isEmpty) return false;
    try {
      final response = await http.post(
        Uri.parse('$base/v1/validate'),
        headers: const {'content-type': 'application/json'},
        body: jsonEncode({'entitlement': entitlement, 'installation_id': await _installationId()}),
      ).timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) return false;
      return (jsonDecode(response.body) as Map<String, dynamic>)['valid'] == true;
    } catch (_) { return false; }
  }

  Future<void> deactivateLocally() async => _storage.delete(key: _entitlementKey);
}
