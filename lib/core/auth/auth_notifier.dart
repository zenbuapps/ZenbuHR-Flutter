import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'auth_repository.dart';
import 'auth_state.dart';

const _accessTokenKey = 'access_token';
const _refreshTokenKey = 'refresh_token';

final authNotifierProvider =
    StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  throw UnimplementedError(
    'authNotifierProvider must be overridden at app startup',
  );
});

class AuthNotifier extends StateNotifier<AuthState> {
  final AuthRepository _repository;
  final FlutterSecureStorage _storage;

  AuthNotifier({
    required AuthRepository repository,
    FlutterSecureStorage? storage,
  })  : _repository = repository,
        _storage = storage ?? const FlutterSecureStorage(),
        super(const AuthState());

  Future<void> login(String email, String password) async {
    debugPrint('[AuthNotifier] login attempt: email=$email');
    state = state.copyWith(isLoading: true, error: null);
    try {
      final data = await _repository.login(email, password);
      debugPrint('[AuthNotifier] login success');
      final accessToken = data['accessToken'] as String;
      // refreshToken may be in body OR httpOnly cookie (cookie handled by browser)
      final refreshToken = data['refreshToken'] as String? ?? accessToken;

      await _storage.write(key: _accessTokenKey, value: accessToken);
      await _storage.write(key: _refreshTokenKey, value: refreshToken);

      state = state.copyWith(
        accessToken: accessToken,
        refreshToken: refreshToken,
        isLoading: false,
      );

      final meData = await _repository.getMe();
      final user = UserProfile.fromJson(meData);

      state = state.copyWith(
        user: user,
        isAuthenticated: true,
      );
    } catch (e) {
      String errorMsg = '登入失敗，請檢查帳號密碼';
      if (kDebugMode && e is Exception) {
        errorMsg = 'DEBUG: ${e.toString()}';
      }
      state = state.copyWith(
        isLoading: false,
        error: errorMsg,
      );
    }
  }

  Future<bool> refresh() async {
    try {
      final currentRefreshToken =
          state.refreshToken ?? await _storage.read(key: _refreshTokenKey);
      if (currentRefreshToken == null) return false;

      final data = await _repository.refreshToken(currentRefreshToken);
      final newAccessToken = data['accessToken'] as String;
      final newRefreshToken =
          data['refreshToken'] as String? ?? currentRefreshToken;

      await _storage.write(key: _accessTokenKey, value: newAccessToken);
      await _storage.write(key: _refreshTokenKey, value: newRefreshToken);

      state = state.copyWith(
        accessToken: newAccessToken,
        refreshToken: newRefreshToken,
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> tryAutoLogin() async {
    final accessToken = await _storage.read(key: _accessTokenKey);
    debugPrint('[AuthNotifier] tryAutoLogin: token ${accessToken != null ? "exists" : "null"}');
    if (accessToken == null) return;

    state = state.copyWith(
      accessToken: accessToken,
      refreshToken: await _storage.read(key: _refreshTokenKey),
      isLoading: true,
    );

    try {
      final meData = await _repository.getMe();
      final user = UserProfile.fromJson(meData);
      state = state.copyWith(
        user: user,
        isAuthenticated: true,
        isLoading: false,
      );
    } catch (_) {
      await _storage.deleteAll();
      state = const AuthState();
    }
  }

  Future<void> logout() async {
    await _repository.logout();
    await _storage.deleteAll();
    state = const AuthState();
  }
}
