import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/auth/auth_notifier.dart';

class LeaveState {
  final List<Map<String, dynamic>> quotas;
  final List<Map<String, dynamic>> requests;
  final List<Map<String, dynamic>> policies;
  final bool isLoading;
  final String? error;
  final String? employeeId;

  const LeaveState({
    this.quotas = const [],
    this.requests = const [],
    this.policies = const [],
    this.isLoading = false,
    this.error,
    this.employeeId,
  });

  LeaveState copyWith({
    List<Map<String, dynamic>>? quotas,
    List<Map<String, dynamic>>? requests,
    List<Map<String, dynamic>>? policies,
    bool? isLoading,
    String? error,
    String? employeeId,
    bool clearError = false,
  }) {
    return LeaveState(
      quotas: quotas ?? this.quotas,
      requests: requests ?? this.requests,
      policies: policies ?? this.policies,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
      employeeId: employeeId ?? this.employeeId,
    );
  }
}

final leaveNotifierProvider =
    StateNotifierProvider<LeaveNotifier, LeaveState>((ref) {
  return LeaveNotifier(ref);
});

class LeaveNotifier extends StateNotifier<LeaveState> {
  final Ref _ref;
  String? _cachedEmployeeId;

  LeaveNotifier(this._ref) : super(const LeaveState());

  Dio get _dio => _ref.read(dioProvider);

  String? get _companyId => _ref.read(authNotifierProvider).user?.companyId;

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

      final companyId = _companyId;
      final year = DateTime.now().year;

      final results = await Future.wait([
        _dio.get('/leave/quotas', queryParameters: {
          'employeeId': employeeId,
          'year': year,
        }),
        _dio.get('/leave/requests', queryParameters: {
          'employeeId': employeeId,
          'limit': 50,
        }),
        if (companyId != null)
          _dio.get('/leave/policies', queryParameters: {
            'companyId': companyId,
          }),
      ]);

      final quotas = List<Map<String, dynamic>>.from(
        results[0].data is List ? results[0].data : (results[0].data['data'] ?? []),
      );
      final requestsData = results[1].data;
      final requests = List<Map<String, dynamic>>.from(
        requestsData is List ? requestsData : (requestsData['data'] ?? []),
      );
      final policies = results.length > 2
          ? List<Map<String, dynamic>>.from(
              results[2].data is List ? results[2].data : (results[2].data['data'] ?? []),
            )
          : <Map<String, dynamic>>[];

      state = state.copyWith(
        quotas: quotas,
        requests: requests,
        policies: policies,
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: '載入休假資料失敗',
      );
    }
  }

  Future<bool> applyLeave(Map<String, dynamic> data) async {
    try {
      await _dio.post('/leave/requests', data: data);
      // Reload requests after applying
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
}
