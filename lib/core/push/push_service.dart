import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api_client.dart';

final pushServiceProvider = Provider<PushService>((ref) {
  final dio = ref.read(dioProvider);
  return PushService(dio);
});

class PushService {
  final Dio _dio;

  PushService(this._dio);

  /// Register device token with backend.
  /// Call this after login when Firebase is configured.
  Future<void> registerToken(String token, String platform) async {
    try {
      await _dio.post('/auth/register-device', data: {
        'token': token,
        'platform': platform,
      });
    } catch (e) {
      debugPrint('[PushService] Failed to register token: $e');
    }
  }

  /// Unregister device token on logout.
  Future<void> unregisterToken(String token) async {
    try {
      await _dio.post('/auth/unregister-device', data: {
        'token': token,
      });
    } catch (e) {
      debugPrint('[PushService] Failed to unregister token: $e');
    }
  }
}
