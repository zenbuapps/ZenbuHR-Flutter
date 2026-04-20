import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/auth/auth_notifier.dart';

class ClaimsState {
  final List<Map<String, dynamic>> claims;
  final List<Map<String, dynamic>> categories;
  final bool isLoading;
  final String? error;
  final String? employeeId;

  const ClaimsState({
    this.claims = const [],
    this.categories = const [],
    this.isLoading = false,
    this.error,
    this.employeeId,
  });

  ClaimsState copyWith({
    List<Map<String, dynamic>>? claims,
    List<Map<String, dynamic>>? categories,
    bool? isLoading,
    String? error,
    String? employeeId,
    bool clearError = false,
  }) {
    return ClaimsState(
      claims: claims ?? this.claims,
      categories: categories ?? this.categories,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
      employeeId: employeeId ?? this.employeeId,
    );
  }
}

final claimsNotifierProvider =
    StateNotifierProvider<ClaimsNotifier, ClaimsState>((ref) {
  return ClaimsNotifier(ref);
});

class ClaimsNotifier extends StateNotifier<ClaimsState> {
  final Ref _ref;
  String? _cachedEmployeeId;

  ClaimsNotifier(this._ref) : super(const ClaimsState());

  Dio get _dio => _ref.read(dioProvider);

  String? _getEmployeeId() {
    if (_cachedEmployeeId != null) return _cachedEmployeeId;
    _cachedEmployeeId = _ref.read(authNotifierProvider).user?.employeeId;
    return _cachedEmployeeId;
  }

  Future<void> loadAll() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final employeeId = _getEmployeeId();
      if (employeeId == null) {
        state = state.copyWith(
          isLoading: false,
          error: '無法取得員工資訊',
        );
        return;
      }
      state = state.copyWith(employeeId: employeeId);

      final results = await Future.wait([
        _dio.get('/claims', queryParameters: {
          'employeeId': employeeId,
          'limit': 50,
        }),
        _dio.get('/claims/categories'),
      ]);

      final claimsData = results[0].data;
      final claimsList = List<Map<String, dynamic>>.from(
        claimsData is List
            ? claimsData
            : (claimsData['data'] ?? []),
      );
      final categoriesData = results[1].data;
      final categoriesList = List<Map<String, dynamic>>.from(
        categoriesData is List
            ? categoriesData
            : (categoriesData['data'] ?? []),
      );

      state = state.copyWith(
        claims: claimsList,
        categories: categoriesList,
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: '載入請款資料失敗',
      );
    }
  }

  Future<bool> submitClaim(Map<String, dynamic> data) async {
    try {
      await _dio.post('/claims', data: data);
      await loadAll();
      return true;
    } on DioException catch (e) {
      state = state.copyWith(
        error: e.response?.data?['message'] as String? ?? '申請失敗',
      );
      return false;
    } catch (_) {
      state = state.copyWith(error: '申請失敗，請稍後再試');
      return false;
    }
  }

  Future<String?> uploadReceipt(String filePath) async {
    try {
      final formData = FormData.fromMap({
        'file': await MultipartFile.fromFile(filePath),
      });
      final response = await _dio.post('/uploads', data: formData);
      return response.data['url'] as String?;
    } catch (_) {
      return null;
    }
  }
}
