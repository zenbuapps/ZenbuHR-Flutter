import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const kApiBaseUrl = kReleaseMode
    ? 'https://dev.hr.zenbuapps.com/api/v1'
    : 'http://localhost:3002/api/v1';

/// Raw Dio instance — no auth interceptor (avoids circular dependency).
/// Auth interceptor is added in main.dart after ProviderContainer is ready.
final dioProvider = Provider<Dio>((ref) {
  final dio = Dio(
    BaseOptions(
      baseUrl: kApiBaseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
      sendTimeout: const Duration(seconds: 10),
    ),
  );

  // Only add log interceptor in debug mode
  if (kDebugMode) {
    dio.interceptors.add(LogInterceptor(
      requestBody: true,
      responseBody: true,
    ));
  }

  return dio;
});
