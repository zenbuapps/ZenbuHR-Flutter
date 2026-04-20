import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geocoding/geocoding.dart' as geocoding;
import 'package:intl/intl.dart';

import '../../core/api/api_client.dart';
import '../../core/auth/auth_notifier.dart';
import '../../core/location/location_service.dart';
import '../../core/storage/offline_clock_queue.dart';

enum ClockStatus { idle, locating, verifying, success, error, offline }

class ClockState {
  final ClockStatus status;
  final String? todayClockIn;
  final String? todayClockOut;
  final double? currentLat;
  final double? currentLng;
  final String? currentAddress;
  final String? errorMessage;
  final int pendingOfflineCount;
  final bool isLoading;

  const ClockState({
    this.status = ClockStatus.idle,
    this.todayClockIn,
    this.todayClockOut,
    this.currentLat,
    this.currentLng,
    this.currentAddress,
    this.errorMessage,
    this.pendingOfflineCount = 0,
    this.isLoading = false,
  });

  ClockState copyWith({
    ClockStatus? status,
    String? todayClockIn,
    String? todayClockOut,
    double? currentLat,
    double? currentLng,
    String? currentAddress,
    String? errorMessage,
    int? pendingOfflineCount,
    bool? isLoading,
    bool clearClockIn = false,
    bool clearClockOut = false,
    bool clearError = false,
  }) {
    return ClockState(
      status: status ?? this.status,
      todayClockIn:
          clearClockIn ? null : (todayClockIn ?? this.todayClockIn),
      todayClockOut:
          clearClockOut ? null : (todayClockOut ?? this.todayClockOut),
      currentLat: currentLat ?? this.currentLat,
      currentLng: currentLng ?? this.currentLng,
      currentAddress: currentAddress ?? this.currentAddress,
      errorMessage:
          clearError ? null : (errorMessage ?? this.errorMessage),
      pendingOfflineCount:
          pendingOfflineCount ?? this.pendingOfflineCount,
      isLoading: isLoading ?? this.isLoading,
    );
  }

  bool get hasClockedIn => todayClockIn != null;
  bool get hasClockedOut => todayClockOut != null;
}

final clockNotifierProvider =
    StateNotifierProvider<ClockNotifier, ClockState>((ref) {
  return ClockNotifier(ref);
});

class ClockNotifier extends StateNotifier<ClockState> {
  final Ref _ref;
  final LocationService _locationService = LocationService();
  final OfflineClockQueue _offlineQueue = OfflineClockQueue();
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  String? _cachedEmployeeId;

  ClockNotifier(this._ref) : super(const ClockState()) {
    _listenConnectivity();
    loadToday();
  }

  Dio get _dio => _ref.read(dioProvider);

  String? get _employeeId =>
      _ref.read(authNotifierProvider).user?.employeeId;

  String? get _companyId =>
      _ref.read(authNotifierProvider).user?.companyId;

  void _listenConnectivity() {
    _connectivitySub =
        Connectivity().onConnectivityChanged.listen((results) {
      final hasConnection =
          results.any((r) => r != ConnectivityResult.none);
      if (hasConnection) {
        syncOffline();
      }
    });
  }

  String? _getEmployeeId() {
    if (_cachedEmployeeId != null) return _cachedEmployeeId;
    _cachedEmployeeId = _employeeId;
    return _cachedEmployeeId;
  }

  Future<void> _updateCurrentLocation() async {
    try {
      final position = await _locationService.getCurrentPosition();
      final lat = position.latitude;
      final lng = position.longitude;
      state = state.copyWith(currentLat: lat, currentLng: lng);

      // Reverse geocode
      final placemarks = await geocoding.placemarkFromCoordinates(lat, lng);
      if (placemarks.isNotEmpty) {
        final p = placemarks.first;
        final parts = <String>[
          if (p.subLocality != null && p.subLocality!.isNotEmpty) p.subLocality!,
          if (p.thoroughfare != null && p.thoroughfare!.isNotEmpty) p.thoroughfare!,
          if (p.subThoroughfare != null && p.subThoroughfare!.isNotEmpty) p.subThoroughfare!,
          if (p.locality != null && p.locality!.isNotEmpty) p.locality!,
          if (p.administrativeArea != null && p.administrativeArea!.isNotEmpty) p.administrativeArea!,
        ];
        if (parts.isNotEmpty) {
          state = state.copyWith(currentAddress: parts.join(' '));
        }
      }
    } catch (_) {
      // Location unavailable — not critical for loading
    }
  }

  Future<void> loadToday() async {
    state = state.copyWith(isLoading: true, clearError: true);

    // Get current location + address in background
    _updateCurrentLocation();

    try {
      final employeeId = _getEmployeeId();
      if (employeeId == null) {
        state = state.copyWith(isLoading: false);
        return;
      }

      final response = await _dio.get('/attendance/today',
          queryParameters: {'employeeId': employeeId});
      final data = response.data;
      state = state.copyWith(
        todayClockIn: data['clockIn'] as String?,
        todayClockOut: data['clockOut'] as String?,
        isLoading: false,
        status: ClockStatus.idle,
      );
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        // No record for today — that's normal
        state = state.copyWith(
          isLoading: false,
          clearClockIn: true,
          clearClockOut: true,
          status: ClockStatus.idle,
        );
      } else {
        state = state.copyWith(
          isLoading: false,
          status: ClockStatus.error,
          errorMessage: '無法載入今日出勤紀錄',
        );
      }
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        status: ClockStatus.error,
        errorMessage: '無法載入今日出勤紀錄',
      );
    }

    // Update offline count
    final count = await _offlineQueue.pendingCount;
    state = state.copyWith(pendingOfflineCount: count);
  }

  Future<void> clockIn() async {
    state = state.copyWith(status: ClockStatus.locating, clearError: true);

    double? lat;
    double? lng;
    try {
      final position = await _locationService.getCurrentPosition();
      lat = position.latitude;
      lng = position.longitude;
      state = state.copyWith(
        currentLat: lat,
        currentLng: lng,
        status: ClockStatus.verifying,
      );

      // Reverse geocode to get address
      try {
        final placemarks = await geocoding.placemarkFromCoordinates(lat!, lng!);
        if (placemarks.isNotEmpty) {
          final p = placemarks.first;
          final parts = <String>[
            if (p.subLocality != null && p.subLocality!.isNotEmpty) p.subLocality!,
            if (p.thoroughfare != null && p.thoroughfare!.isNotEmpty) p.thoroughfare!,
            if (p.subThoroughfare != null && p.subThoroughfare!.isNotEmpty) p.subThoroughfare!,
            if (p.locality != null && p.locality!.isNotEmpty) p.locality!,
            if (p.administrativeArea != null && p.administrativeArea!.isNotEmpty) p.administrativeArea!,
          ];
          final address = parts.isNotEmpty ? parts.join(' ') : '${lat!.toStringAsFixed(4)}, ${lng!.toStringAsFixed(4)}';
          state = state.copyWith(currentAddress: address);
        }
      } catch (_) {
        // Geocoding failed — show coordinates as fallback
        state = state.copyWith(currentAddress: '${lat!.toStringAsFixed(6)}, ${lng!.toStringAsFixed(6)}');
      }
    } catch (e) {
      // Allow clock-in without GPS
      state = state.copyWith(status: ClockStatus.verifying);
    }

    final employeeId = _getEmployeeId();
    if (employeeId == null) {
      state = state.copyWith(
        status: ClockStatus.error,
        errorMessage: '無法取得員工資訊',
      );
      return;
    }

    // Check connectivity
    final connectivityResults = await Connectivity().checkConnectivity();
    final isOffline =
        connectivityResults.every((r) => r == ConnectivityResult.none);

    if (isOffline) {
      await _saveOffline('clock-in', employeeId, _companyId ?? '', lat, lng);
      return;
    }

    try {
      final body = <String, dynamic>{
        'employeeId': employeeId,
      };
      if (lat != null) body['lat'] = lat;
      if (lng != null) body['lng'] = lng;

      await _dio.post('/attendance/clock-in', data: body);

      final now = DateTime.now().toIso8601String();
      state = state.copyWith(
        status: ClockStatus.success,
        todayClockIn: now,
      );
    } on DioException catch (e) {
      state = state.copyWith(
        status: ClockStatus.error,
        errorMessage: e.response?.data?['message'] as String? ?? '打卡失敗',
      );
    } catch (_) {
      state = state.copyWith(
        status: ClockStatus.error,
        errorMessage: '打卡失敗，請稍後再試',
      );
    }
  }

  Future<void> clockOut() async {
    state = state.copyWith(status: ClockStatus.locating, clearError: true);

    double? lat;
    double? lng;
    try {
      final position = await _locationService.getCurrentPosition();
      lat = position.latitude;
      lng = position.longitude;
      state = state.copyWith(
        currentLat: lat,
        currentLng: lng,
        status: ClockStatus.verifying,
      );
    } catch (e) {
      state = state.copyWith(status: ClockStatus.verifying);
    }

    final employeeId = _getEmployeeId();
    if (employeeId == null) {
      state = state.copyWith(
        status: ClockStatus.error,
        errorMessage: '無法取得員工資訊',
      );
      return;
    }

    final connectivityResults = await Connectivity().checkConnectivity();
    final isOffline =
        connectivityResults.every((r) => r == ConnectivityResult.none);

    if (isOffline) {
      await _saveOffline('clock-out', employeeId, _companyId ?? '', lat, lng);
      return;
    }

    try {
      final body = <String, dynamic>{
        'employeeId': employeeId,
      };
      if (lat != null) body['lat'] = lat;
      if (lng != null) body['lng'] = lng;

      await _dio.post('/attendance/clock-out', data: body);

      final now = DateTime.now().toIso8601String();
      state = state.copyWith(
        status: ClockStatus.success,
        todayClockOut: now,
      );
    } on DioException catch (e) {
      state = state.copyWith(
        status: ClockStatus.error,
        errorMessage: e.response?.data?['message'] as String? ?? '打卡失敗',
      );
    } catch (_) {
      state = state.copyWith(
        status: ClockStatus.error,
        errorMessage: '打卡失敗，請稍後再試',
      );
    }
  }

  Future<void> _saveOffline(String type, String employeeId,
      String companyId, double? lat, double? lng) async {
    final now = DateTime.now();
    final entry = OfflineClockEntry(
      type: type,
      employeeId: employeeId,
      companyId: companyId,
      date: DateFormat('yyyy-MM-dd').format(now),
      timestamp: now.toIso8601String(),
      lat: lat,
      lng: lng,
    );
    await _offlineQueue.add(entry);
    final count = await _offlineQueue.pendingCount;

    if (type == 'clock-in') {
      state = state.copyWith(
        status: ClockStatus.offline,
        todayClockIn: now.toIso8601String(),
        pendingOfflineCount: count,
      );
    } else {
      state = state.copyWith(
        status: ClockStatus.offline,
        todayClockOut: now.toIso8601String(),
        pendingOfflineCount: count,
      );
    }
  }

  Future<void> syncOffline() async {
    final entries = await _offlineQueue.getAll();
    if (entries.isEmpty) return;

    int synced = 0;
    for (int i = 0; i < entries.length; i++) {
      final entry = entries[i];
      try {
        final type = entry['type'] as String;
        final endpoint =
            type == 'clock-in' ? '/attendance/clock-in' : '/attendance/clock-out';
        final body = <String, dynamic>{
          'employeeId': entry['employeeId'],
        };
        if (entry['lat'] != null) body['lat'] = entry['lat'];
        if (entry['lng'] != null) body['lng'] = entry['lng'];

        await _dio.post(endpoint, data: body);
        synced++;
      } catch (_) {
        // Stop syncing on first failure to preserve order
        break;
      }
    }

    if (synced > 0) {
      // Remove synced entries from front
      for (int i = 0; i < synced; i++) {
        await _offlineQueue.removeAt(0);
      }
    }

    final count = await _offlineQueue.pendingCount;
    state = state.copyWith(pendingOfflineCount: count);

    // Reload today's data after sync
    if (synced > 0) {
      await loadToday();
    }
  }

  @override
  void dispose() {
    _connectivitySub?.cancel();
    super.dispose();
  }
}
