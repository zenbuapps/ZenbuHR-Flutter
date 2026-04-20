import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'clock_notifier.dart';
import 'widgets/clock_button.dart';

class ClockScreen extends ConsumerStatefulWidget {
  const ClockScreen({super.key});

  @override
  ConsumerState<ClockScreen> createState() => _ClockScreenState();
}

class _ClockScreenState extends ConsumerState<ClockScreen> {
  late Timer _timer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final clockState = ref.watch(clockNotifierProvider);
    final notifier = ref.read(clockNotifierProvider.notifier);
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => notifier.loadToday(),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: SizedBox(
              height: MediaQuery.of(context).size.height -
                  MediaQuery.of(context).padding.top -
                  kBottomNavigationBarHeight,
              child: Column(
                children: [
                  // Custom header
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                    child: Row(
                      children: [
                        Text(
                          '打卡',
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            fontSize: 24,
                          ),
                        ),
                        const Spacer(),
                        if (clockState.pendingOfflineCount > 0)
                          Badge(
                            label:
                                Text('${clockState.pendingOfflineCount}'),
                            child: IconButton(
                              icon: const Icon(Icons.cloud_off),
                              tooltip:
                                  '${clockState.pendingOfflineCount} 筆待同步',
                              onPressed: () => notifier.syncOffline(),
                            ),
                          ),
                        IconButton(
                          icon: const Icon(Icons.refresh_rounded),
                          onPressed: () => notifier.loadToday(),
                        ),
                      ],
                    ),
                  ),

                  const Spacer(flex: 2),

                  // Current time (huge)
                  Text(
                    DateFormat('HH:mm:ss').format(_now),
                    style: theme.textTheme.displayLarge?.copyWith(
                      fontWeight: FontWeight.w200,
                      fontSize: 60,
                      letterSpacing: 6,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    DateFormat('yyyy年MM月dd日 EEEE', 'zh_TW').format(_now),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),

                  const SizedBox(height: 32),

                  // Location card
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: _buildLocationCard(clockState, theme),
                  ),

                  const Spacer(flex: 1),

                  // Clock button
                  Center(child: _buildClockButton(clockState, notifier)),
                  const SizedBox(height: 12),
                  // Label below button
                  Text(
                    _buttonLabel(clockState),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w500,
                    ),
                  ),

                  const Spacer(flex: 1),

                  // Status info at bottom
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: _buildStatusRow(clockState, theme),
                  ),

                  // Error message
                  if (clockState.errorMessage != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.errorContainer,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.error_outline,
                                color: theme.colorScheme.error, size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                clockState.errorMessage!,
                                style: TextStyle(
                                    color: theme.colorScheme.error),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                  // Offline badge
                  if (clockState.status == ClockStatus.offline)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF3E0),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.cloud_off,
                                color: Colors.orange.shade700, size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '已離線打卡，連線後將自動同步',
                                style: TextStyle(
                                    color: Colors.orange.shade800),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                  const Spacer(flex: 1),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _buttonLabel(ClockState clockState) {
    if (clockState.hasClockedOut) return '已完成';
    if (clockState.hasClockedIn) return '下班打卡';
    return '上班打卡';
  }

  Widget _buildLocationCard(ClockState clockState, ThemeData theme) {
    final hasLocation =
        clockState.currentLat != null && clockState.currentLng != null;
    final isLocating = clockState.status == ClockStatus.locating;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 20,
            offset: const Offset(0, 4),
            spreadRadius: 0,
          ),
        ],
      ),
      child: Row(
        children: [
          Icon(
            Icons.location_on_outlined,
            color: hasLocation
                ? theme.colorScheme.primary
                : theme.colorScheme.outline,
            size: 22,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: isLocating
                ? Row(
                    children: [
                      const SizedBox(
                        width: 14,
                        height: 14,
                        child:
                            CircularProgressIndicator(strokeWidth: 2),
                      ),
                      const SizedBox(width: 8),
                      Text('定位中...',
                          style: theme.textTheme.bodyMedium),
                    ],
                  )
                : hasLocation
                    ? Text(
                        clockState.currentAddress ??
                            '${clockState.currentLat!.toStringAsFixed(6)}, ${clockState.currentLng!.toStringAsFixed(6)}',
                        style: theme.textTheme.bodyMedium,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      )
                    : Text('尚未定位',
                        style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.outline)),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusRow(ClockState clockState, ThemeData theme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 20,
            offset: const Offset(0, 4),
            spreadRadius: 0,
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          Column(
            children: [
              Text('上班',
                  style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant)),
              const SizedBox(height: 4),
              Text(
                _formatTime(clockState.todayClockIn),
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          Container(
            height: 30,
            width: 1,
            color: theme.colorScheme.outlineVariant,
          ),
          Column(
            children: [
              Text('下班',
                  style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant)),
              const SizedBox(height: 4),
              Text(
                _formatTime(clockState.todayClockOut),
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildClockButton(ClockState clockState, ClockNotifier notifier) {
    final isProcessing = clockState.status == ClockStatus.locating ||
        clockState.status == ClockStatus.verifying;

    if (clockState.hasClockedOut) {
      return const ClockButton(type: ClockButtonType.done);
    } else if (clockState.hasClockedIn) {
      return ClockButton(
        type: ClockButtonType.clockOut,
        isLoading: isProcessing,
        onPressed: () => notifier.clockOut(),
      );
    } else {
      return ClockButton(
        type: ClockButtonType.clockIn,
        isLoading: isProcessing,
        onPressed: () => notifier.clockIn(),
      );
    }
  }

  String _formatTime(String? isoTimestamp) {
    if (isoTimestamp == null) return '--:--';
    try {
      final dt = DateTime.parse(isoTimestamp);
      return DateFormat('HH:mm').format(dt);
    } catch (_) {
      return '--:--';
    }
  }
}
