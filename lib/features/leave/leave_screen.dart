import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../shared/utils.dart';
import 'leave_notifier.dart';

class LeaveScreen extends ConsumerStatefulWidget {
  const LeaveScreen({super.key});

  @override
  ConsumerState<LeaveScreen> createState() => _LeaveScreenState();
}

class _LeaveScreenState extends ConsumerState<LeaveScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    Future.microtask(() {
      ref.read(leaveNotifierProvider.notifier).loadAll();
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  static const _pastelColors = [
    Color(0xFFE8F0FE),
    Color(0xFFFCE8EC),
    Color(0xFFE8F5E9),
    Color(0xFFEDE7F6),
    Color(0xFFFFF3E0),
  ];

  @override
  Widget build(BuildContext context) {
    final leaveState = ref.watch(leaveNotifierProvider);
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: leaveState.isLoading
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: () =>
                    ref.read(leaveNotifierProvider.notifier).loadAll(),
                child: CustomScrollView(
                  slivers: [
                    // Header
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                        child: Row(
                          children: [
                            Text(
                              '休假',
                              style:
                                  theme.textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                fontSize: 28,
                              ),
                            ),
                            const Spacer(),
                            GestureDetector(
                              onTap: () => context.go('/leave/apply'),
                              child: Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.primary,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: const Icon(
                                  Icons.add_rounded,
                                  color: Colors.white,
                                  size: 24,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Balance cards
                    if (leaveState.quotas.isNotEmpty)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 24),
                          child: SizedBox(
                            height: 150,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 24),
                              itemCount: leaveState.quotas.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(width: 12),
                              itemBuilder: (context, index) {
                                return _buildQuotaCard(
                                    leaveState.quotas[index],
                                    theme,
                                    index);
                              },
                            ),
                          ),
                        ),
                      ),

                    // Tab bar
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(24, 28, 24, 0),
                        child: Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFFF0F0EC),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: const EdgeInsets.all(4),
                          child: TabBar(
                            controller: _tabController,
                            indicator: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(10),
                              boxShadow: [
                                BoxShadow(
                                  color:
                                      Colors.black.withValues(alpha: 0.05),
                                  blurRadius: 4,
                                  offset: const Offset(0, 1),
                                ),
                              ],
                            ),
                            indicatorSize: TabBarIndicatorSize.tab,
                            dividerColor: Colors.transparent,
                            labelColor: theme.colorScheme.onSurface,
                            unselectedLabelColor:
                                theme.colorScheme.onSurfaceVariant,
                            labelStyle:
                                theme.textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                            tabs: const [
                              Tab(text: '全部'),
                              Tab(text: '待核准'),
                              Tab(text: '已核准'),
                            ],
                          ),
                        ),
                      ),
                    ),

                    const SliverToBoxAdapter(
                      child: SizedBox(height: 16),
                    ),

                    // Request list (filtered by tab but using same list for simplicity)
                    SliverFillRemaining(
                      child: TabBarView(
                        controller: _tabController,
                        children: [
                          _buildRequestList(
                              leaveState.requests, null, theme),
                          _buildRequestList(
                              leaveState.requests, 'PENDING', theme),
                          _buildRequestList(
                              leaveState.requests, 'APPROVED', theme),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildQuotaCard(
      Map<String, dynamic> quota, ThemeData theme, int index) {
    final policyName = quota['policyName'] as String? ??
        quota['policy']?['name'] as String? ??
        '假別';
    final total = toDouble(quota['totalDays'] ?? quota['entitled']);
    final used = toDouble(quota['usedDays'] ?? quota['used']);
    final remaining = total - used;
    final progress = total > 0 ? (used / total).clamp(0.0, 1.0) : 0.0;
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
          // Circular progress
          Center(
            child: SizedBox(
              width: 48,
              height: 48,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CircularProgressIndicator(
                    value: progress,
                    strokeWidth: 4,
                    backgroundColor: Colors.black.withValues(alpha: 0.08),
                    color: progress > 0.8
                        ? const Color(0xFFE53935)
                        : const Color(0xFF2563EB),
                  ),
                  Text(
                    remaining.toStringAsFixed(0),
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          Center(
            child: Text(
              '${used.toStringAsFixed(0)}/${total.toStringAsFixed(0)}天',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRequestList(
      List<Map<String, dynamic>> allRequests,
      String? statusFilter,
      ThemeData theme) {
    final requests = statusFilter == null
        ? allRequests
        : allRequests
            .where((r) =>
                (r['status'] as String?)?.toUpperCase() == statusFilter)
            .toList();

    if (requests.isEmpty) {
      return Center(
        child: Text(
          '尚無休假紀錄',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.outline,
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      itemCount: requests.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        return _buildRequestCard(requests[index], theme);
      },
    );
  }

  Widget _buildRequestCard(Map<String, dynamic> req, ThemeData theme) {
    final status = req['status'] as String? ?? '';
    final policyName = req['policyName'] as String? ??
        req['policy']?['name'] as String? ??
        '休假';
    final startDate = req['startDate'] as String? ?? '';
    final endDate = req['endDate'] as String? ?? '';
    final totalDays = req['totalDays'] ?? 1;
    final reason = req['reason'] as String? ?? '';

    Color badgeColor;
    String badgeText;
    switch (status.toUpperCase()) {
      case 'PENDING':
        badgeColor = Colors.orange;
        badgeText = '待核准';
        break;
      case 'APPROVED':
        badgeColor = Colors.green;
        badgeText = '已核准';
        break;
      case 'REJECTED':
        badgeColor = Colors.red;
        badgeText = '已駁回';
        break;
      default:
        badgeColor = Colors.grey;
        badgeText = status;
    }

    String dateRange = '';
    try {
      final start = DateTime.parse(startDate);
      final end = DateTime.parse(endDate);
      final fmt = DateFormat('MM/dd');
      dateRange = '${fmt.format(start)} - ${fmt.format(end)}';
    } catch (_) {
      dateRange = '$startDate ~ $endDate';
    }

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
          // Color dot
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: badgeColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      policyName,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: badgeColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(100),
                      ),
                      child: Text(
                        badgeText,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: badgeColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '$dateRange ($totalDays天)',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                if (reason.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    reason,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.outline,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
