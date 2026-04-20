import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_notifier.dart';

class AuthInterceptor extends Interceptor {
  final ProviderContainer _container;
  final Dio _dio;
  bool _isRefreshing = false;

  AuthInterceptor(this._container, this._dio);

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final token = _container.read(authNotifierProvider).accessToken;
    if (token != null) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    if (err.response?.statusCode != 401 || _isRefreshing) {
      return handler.next(err);
    }

    final path = err.requestOptions.path;
    if (path.contains('/auth/login') || path.contains('/auth/refresh')) {
      return handler.next(err);
    }

    _isRefreshing = true;
    try {
      final refreshed =
          await _container.read(authNotifierProvider.notifier).refresh();
      _isRefreshing = false;

      if (refreshed) {
        final token = _container.read(authNotifierProvider).accessToken;
        err.requestOptions.headers['Authorization'] = 'Bearer $token';
        final response = await _dio.fetch(err.requestOptions);
        return handler.resolve(response);
      }
    } catch (_) {
      _isRefreshing = false;
    }

    _container.read(authNotifierProvider.notifier).logout();
    handler.next(err);
  }
}
