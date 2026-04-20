import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/api/api_client.dart';
import '../../core/auth/auth_notifier.dart';
import '../../shared/utils.dart';
import '../clock/clock_notifier.dart';

/// Resolves employee ID from auth state (returned by /auth/me).
final _employeeIdProvider = Provider.autoDispose<String?>((ref) {
  final authState = ref.read(authNotifierProvider);
  return authState.user?.employeeId;
});

/// Provider that fetches leave quotas for the current user.
final _leaveQuotasProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final dio = ref.read(dioProvider);
  final employeeId = ref.watch(_employeeIdProvider);
  if (employeeId == null) return [];

  final year = DateTime.now().year;
  final response = await dio.get('/leave/quotas', queryParameters: {
    'employeeId': employeeId,
    'year': year,
  });
  final data = response.data;
  final list = data is List ? data : (data['data'] ?? []);
  return List<Map<String, dynamic>>.from(list);
});

/// Provider that fetches recent leave requests for the activity feed.
final _recentLeaveRequestsProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final dio = ref.read(dioProvider);
  final employeeId = ref.watch(_employeeIdProvider);
  if (employeeId == null) return [];

  final response = await dio.get('/leave/requests', queryParameters: {
    'employeeId': employeeId,
    'limit': 3,
  });
  final data = response.data;
  final list = data is List ? data : (data['data'] ?? []);
  return List<Map<String, dynamic>>.from(list);
});

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref.read(clockNotifierProvider.notifier).loadToday();
    });
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return '早安';
    if (hour < 18) return '午安';
    return '晚安';
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authNotifierProvider);
    final clockState = ref.watch(clockNotifierProvider);
    final leaveQuotas = ref.watch(_leaveQuotasProvider);
    final displayName = authState.user?.employeeName ?? authState.user?.displayName ?? '';
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            ref.read(clockNotifierProvider.notifier).loadToday();
            ref.invalidate(_employeeIdProvider);
            ref.invalidate(_leaveQuotasProvider);
            ref.invalidate(_recentLeaveRequestsProvider);
          },
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. GREETING HEADER
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${_greeting()}，$displayName',
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              fontSize: 28,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            DateFormat('yyyy/MM/dd EEEE', 'zh_TW')
                                .format(DateTime.now()),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () {
                        showModalBottomSheet(
                          context: context,
                          shape: const RoundedRectangleBorder(
                            borderRadius: BorderRadius.vertical(
                                top: Radius.circular(20)),
                          ),
                          builder: (_) => Container(
                            padding: const EdgeInsets.all(24),
                            child: const Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.notifications_none,
                                    size: 48, color: Colors.grey),
                                SizedBox(height: 16),
                                Text('通知',
                                    style: TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold)),
                                SizedBox(height: 8),
                                Text('目前沒有新通知',
                                    style: TextStyle(color: Colors.grey)),
                                SizedBox(height: 24),
                              ],
                            ),
                          ),
                        );
                      },
                      icon: Icon(Icons.notifications_none_rounded,
                          color: theme.colorScheme.onSurfaceVariant),
                    ),
                    IconButton(
                      onPressed: () => context.go('/profile'),
                      icon: Icon(Icons.settings_outlined,
                          color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
                const SizedBox(height: 28),

                // 2. CLOCK STATUS CARD (hero gradient)
                _ClockStatusHeroCard(clockState: clockState),
                const SizedBox(height: 28),

                // 3. QUICK ACTIONS (horizontal scroll)
                _QuickActions(),
                const SizedBox(height: 32),

                // 4. LEAVE BALANCE SECTION
                Row(
                  children: [
                    Text(
                      '假期餘額',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        fontSize: 18,
                      ),
                    ),
                    const Spacer(),
                    GestureDetector(
                      onTap: () => context.go('/leave'),
                      child: Text(
                        '全部 >',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _LeaveBalanceCards(quotasAsync: leaveQuotas),
                const SizedBox(height: 32),

                // 5. MY ACTIVITY SECTION
                _MyActivitySection(
                  recentRequests: ref.watch(_recentLeaveRequestsProvider),
                ),
                const SizedBox(height: 32),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// -- Hero gradient clock status card --
class _ClockStatusHeroCard extends StatelessWidget {
  final ClockState clockState;

  const _ClockStatusHeroCard({required this.clockState});

  String _formatTime(String? isoString) {
    if (isoString == null) return '--:--';
    try {
      final dt = DateTime.parse(isoString).toLocal();
      return DateFormat('HH:mm').format(dt);
    } catch (_) {
      return '--:--';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasClockedIn = clockState.hasClockedIn;
    final hasClockedOut = clockState.hasClockedOut;

    String statusText;
    if (!hasClockedIn) {
      statusText = '尚未打卡';
    } else if (!hasClockedOut) {
      statusText = '工作中';
    } else {
      statusText = '已下班';
    }

    return GestureDetector(
      onTap: () => context.go('/clock'),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF2563EB), Color(0xFF4338CA)],
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF2563EB).withValues(alpha: 0.2),
              blurRadius: 24,
              offset: const Offset(0, 8),
              spreadRadius: 0,
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  '今日出勤',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: Colors.white.withValues(alpha: 0.9),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    statusText,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            if (clockState.isLoading)
              const Center(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2,
                  ),
                ),
              )
            else
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '上班',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: Colors.white.withValues(alpha: 0.7),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _formatTime(clockState.todayClockIn),
                          style: theme.textTheme.headlineSmall?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    height: 40,
                    width: 1,
                    color: Colors.white.withValues(alpha: 0.3),
                  ),
                  const SizedBox(width: 24),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '下班',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: Colors.white.withValues(alpha: 0.7),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _formatTime(clockState.todayClockOut),
                          style: theme.textTheme.headlineSmall?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            if (clockState.pendingOfflineCount > 0) ...[
              const SizedBox(height: 12),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.orange.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${clockState.pendingOfflineCount} 筆離線打卡待同步',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// -- Quick Actions horizontal scroll --
class _QuickActions extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _QuickActionChip(
            icon: Icons.fingerprint,
            label: '打卡',
            color: const Color(0xFFE8F0FE),
            iconColor: const Color(0xFF2563EB),
            onTap: () => context.go('/clock'),
          ),
          const SizedBox(width: 14),
          _QuickActionChip(
            icon: Icons.event_note_outlined,
            label: '請假',
            color: const Color(0xFFE8F5E9),
            iconColor: const Color(0xFF2E7D32),
            onTap: () => context.go('/leave/apply'),
          ),
          const SizedBox(width: 14),
          _QuickActionChip(
            icon: Icons.receipt_long_outlined,
            label: '薪資',
            color: const Color(0xFFFFF3E0),
            iconColor: const Color(0xFFE65100),
            onTap: () => context.go('/payslips'),
          ),
          const SizedBox(width: 14),
          _QuickActionChip(
            icon: Icons.request_quote_outlined,
            label: '請款',
            color: const Color(0xFFEDE7F6),
            iconColor: const Color(0xFF5E35B1),
            onTap: () => context.go('/claims/apply'),
          ),
          const SizedBox(width: 14),
          _QuickActionChip(
            icon: Icons.edit_calendar_outlined,
            label: '補打卡',
            color: const Color(0xFFFCE8EC),
            iconColor: const Color(0xFFAD1457),
            onTap: () => context.go('/clock'),
          ),
        ],
      ),
    );
  }
}

class _QuickActionChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final Color iconColor;
  final VoidCallback onTap;

  const _QuickActionChip({
    required this.icon,
    required this.label,
    required this.color,
    required this.iconColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(100),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 12,
              offset: const Offset(0, 3),
              spreadRadius: 0,
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: iconColor, size: 20),
            const SizedBox(width: 8),
            Text(
              label,
              style: theme.textTheme.labelLarge?.copyWith(
                color: iconColor,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// -- Leave Balance horizontal scroll cards --
class _LeaveBalanceCards extends StatelessWidget {
  final AsyncValue<List<Map<String, dynamic>>> quotasAsync;

  const _LeaveBalanceCards({required this.quotasAsync});

  static const _pastelColors = [
    Color(0xFFE8F0FE), // light blue
    Color(0xFFFCE8EC), // light pink
    Color(0xFFE8F5E9), // light green
    Color(0xFFEDE7F6), // light purple
    Color(0xFFFFF3E0), // light orange
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return quotasAsync.when(
      loading: () => const SizedBox(
        height: 120,
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      ),
      error: (e, _) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          '無法載入休假資料',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.error,
          ),
        ),
      ),
      data: (quotas) {
        if (quotas.isEmpty) {
          return Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '尚無休假額度',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          );
        }

        return SizedBox(
          height: 140,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: quotas.length,
            separatorBuilder: (_, _) => const SizedBox(width: 14),
            itemBuilder: (context, index) {
              final q = quotas[index];
              final policyName = (q['policy']?['name'] ??
                  q['policyName'] ??
                  '假別') as String;
              final total = toDouble(q['totalDays'] ?? q['total']);
              final used = toDouble(q['usedDays'] ?? q['used']);
              final remaining = total - used;
              final progress = total > 0
                  ? (used / total).clamp(0.0, 1.0)
                  : 0.0;
              final bgColor = _pastelColors[index % _pastelColors.length];

              return Container(
                width: 155,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: bgColor,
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
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      policyName,
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const Spacer(),
                    Text(
                      '${remaining.toStringAsFixed(0)} / ${total.toStringAsFixed(0)} 天',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 5,
                        backgroundColor: Colors.black.withValues(alpha: 0.08),
                        color: progress > 0.8
                            ? const Color(0xFFE53935)
                            : const Color(0xFF2563EB),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }
}

// -- My Activity section --
class _MyActivitySection extends StatelessWidget {
  final AsyncValue<List<Map<String, dynamic>>> recentRequests;

  const _MyActivitySection({required this.recentRequests});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '我的動態',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
            fontSize: 18,
          ),
        ),
        const SizedBox(height: 16),
        recentRequests.when(
          loading: () => const SizedBox(
            height: 80,
            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
          ),
          error: (_, _) => _emptyActivityCard(theme),
          data: (requests) {
            if (requests.isEmpty) {
              return _emptyActivityCard(theme);
            }
            return Column(
              children: requests.map((req) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _ActivityCard(request: req),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }

  Widget _emptyActivityCard(ThemeData theme) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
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
      child: Center(
        child: Text(
          '目前沒有新動態',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

class _ActivityCard extends StatelessWidget {
  final Map<String, dynamic> request;

  const _ActivityCard({required this.request});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final status = request['status'] as String? ?? '';
    final policyName = request['policyName'] as String? ??
        request['policy']?['name'] as String? ??
        '休假';
    final startDate = request['startDate'] as String? ?? '';
    final endDate = request['endDate'] as String? ?? '';

    Color dotColor;
    String statusText;
    switch (status.toUpperCase()) {
      case 'PENDING':
        dotColor = Colors.orange;
        statusText = '待核准';
        break;
      case 'APPROVED':
        dotColor = Colors.green;
        statusText = '已核准';
        break;
      case 'REJECTED':
        dotColor = Colors.red;
        statusText = '已駁回';
        break;
      default:
        dotColor = Colors.grey;
        statusText = status;
    }

    String dateRange = '';
    try {
      final start = DateTime.parse(startDate);
      final end = DateTime.parse(endDate);
      final fmt = DateFormat('M/d');
      if (start == end) {
        dateRange = fmt.format(start);
      } else {
        dateRange = '${fmt.format(start)}-${fmt.format(end)}';
      }
    } catch (_) {
      dateRange = startDate;
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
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
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: dotColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              '$policyName申請 $dateRange $statusText',
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
