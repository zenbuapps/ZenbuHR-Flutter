import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api/api_client.dart';

final _approvalsProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, status) async {
  final dio = ref.read(dioProvider);
  final response = await dio.get('/approvals', queryParameters: {
    'status': status,
    'limit': 50,
  });
  final data = response.data;
  if (data is List) return List<Map<String, dynamic>>.from(data);
  return List<Map<String, dynamic>>.from(data['data'] ?? []);
});

class ApprovalsScreen extends ConsumerStatefulWidget {
  const ApprovalsScreen({super.key});

  @override
  ConsumerState<ApprovalsScreen> createState() => _ApprovalsScreenState();
}

class _ApprovalsScreenState extends ConsumerState<ApprovalsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _statuses = ['PENDING', 'APPROVED', 'REJECTED'];
  final _tabLabels = ['待核准', '已核准', '已駁回'];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _approve(String approvalId) async {
    try {
      final dio = ref.read(dioProvider);
      await dio.post('/approvals/$approvalId/approve');
      for (final status in _statuses) {
        ref.invalidate(_approvalsProvider(status));
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('已核准')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('操作失敗')),
        );
      }
    }
  }

  Future<void> _reject(String approvalId) async {
    final commentController = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        title: const Text('駁回原因'),
        content: TextField(
          controller: commentController,
          decoration: const InputDecoration(
            hintText: '請輸入駁回原因（選填）',
          ),
          maxLines: 3,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red,
            ),
            child: const Text('確認駁回'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      final dio = ref.read(dioProvider);
      await dio.post('/approvals/$approvalId/reject', data: {
        'comment': commentController.text.trim(),
      });
      for (final status in _statuses) {
        ref.invalidate(_approvalsProvider(status));
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('已駁回')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('操作失敗')),
        );
      }
    } finally {
      commentController.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pendingAsync = ref.watch(_approvalsProvider('PENDING'));
    final pendingCount = pendingAsync.whenOrNull(
          data: (list) => list.length,
        ) ??
        0;

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Custom header
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
              child: Row(
                children: [
                  Text(
                    '核准',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      fontSize: 28,
                    ),
                  ),
                  if (pendingCount > 0) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.error,
                        borderRadius: BorderRadius.circular(100),
                      ),
                      child: Text(
                        '$pendingCount',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Tab bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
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
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 4,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                  indicatorSize: TabBarIndicatorSize.tab,
                  dividerColor: Colors.transparent,
                  labelColor: theme.colorScheme.onSurface,
                  unselectedLabelColor: theme.colorScheme.onSurfaceVariant,
                  labelStyle: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                  tabs: _tabLabels
                      .map((label) => Tab(text: label))
                      .toList(),
                ),
              ),
            ),
            const SizedBox(height: 8),

            // Tab content
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: _statuses.map((status) {
                  return _buildApprovalList(status, theme);
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildApprovalList(String status, ThemeData theme) {
    final approvalsAsync = ref.watch(_approvalsProvider(status));

    return approvalsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline,
                size: 48, color: theme.colorScheme.error),
            const SizedBox(height: 12),
            Text('載入失敗',
                style: TextStyle(color: theme.colorScheme.error)),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () =>
                  ref.invalidate(_approvalsProvider(status)),
              child: const Text('重試'),
            ),
          ],
        ),
      ),
      data: (approvals) {
        if (approvals.isEmpty) {
          return Center(
            child: Text(
              '無資料',
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.outline,
              ),
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: () async =>
              ref.invalidate(_approvalsProvider(status)),
          child: ListView.separated(
            padding:
                const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
            itemCount: approvals.length,
            separatorBuilder: (_, _) => const SizedBox(height: 14),
            itemBuilder: (context, index) {
              return _buildApprovalCard(
                  approvals[index], status, theme);
            },
          ),
        );
      },
    );
  }

  Widget _buildApprovalCard(
    Map<String, dynamic> approval,
    String status,
    ThemeData theme,
  ) {
    final approvalId = approval['id'] as String? ?? '';
    final entityType = approval['entityType'] as String? ?? '';
    final createdAt = approval['createdAt'] as String? ?? '';

    // Try to get requester name from nested objects
    final requester = approval['requester'] as Map<String, dynamic>?;
    final employee = approval['employee'] as Map<String, dynamic>?;
    String requesterName = '';
    if (requester != null) {
      final last = requester['lastName'] as String? ?? '';
      final first = requester['firstName'] as String? ?? '';
      requesterName = '$last$first'.trim();
    }
    if (requesterName.isEmpty && employee != null) {
      final last = employee['lastName'] as String? ?? '';
      final first = employee['firstName'] as String? ?? '';
      requesterName = '$last$first'.trim();
    }
    if (requesterName.isEmpty) {
      final requesterId = approval['requesterId'] as String? ??
          approval['employeeId'] as String? ??
          '';
      requesterName =
          requesterId.length > 8 ? requesterId.substring(0, 8) : requesterId;
    }

    String typeBadge;
    Color typeColor;
    switch (entityType) {
      case 'LeaveRequest':
        typeBadge = '休假';
        typeColor = const Color(0xFF2563EB);
        break;
      case 'Claim':
        typeBadge = '報銷';
        typeColor = const Color(0xFF7C3AED);
        break;
      case 'Overtime':
        typeBadge = '加班';
        typeColor = const Color(0xFFE65100);
        break;
      case 'AttendanceCorrection':
        typeBadge = '補打卡';
        typeColor = const Color(0xFF00897B);
        break;
      default:
        typeBadge = entityType;
        typeColor = Colors.grey;
    }

    String dateText = '';
    try {
      final dt = DateTime.parse(createdAt);
      dateText = DateFormat('MM/dd HH:mm').format(dt);
    } catch (_) {
      dateText = createdAt;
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Color dot + badge
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: typeColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: typeColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(100),
                ),
                child: Text(
                  typeBadge,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: typeColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  requesterName,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              Text(
                dateText,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.outline,
                ),
              ),
            ],
          ),
          if (status == 'PENDING') ...[
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                OutlinedButton(
                  onPressed: () => _reject(approvalId),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red,
                    minimumSize: const Size(0, 40),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    side: BorderSide(
                        color: Colors.red.withValues(alpha: 0.3)),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 10),
                  ),
                  child: const Text('駁回'),
                ),
                const SizedBox(width: 10),
                FilledButton(
                  onPressed: () => _approve(approvalId),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF43A047),
                    minimumSize: const Size(0, 40),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 10),
                  ),
                  child: const Text('核准'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
