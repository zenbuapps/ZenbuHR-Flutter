import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/api/api_client.dart';
import '../../shared/utils.dart';

final _payrollRunsProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final dio = ref.read(dioProvider);
  final response = await dio.get('/payroll/runs', queryParameters: {
    'page': 1,
    'limit': 24,
  });
  final data = response.data;
  if (data is List) return List<Map<String, dynamic>>.from(data);
  return List<Map<String, dynamic>>.from(data['data'] ?? []);
});

class PayslipListScreen extends ConsumerWidget {
  const PayslipListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final runsAsync = ref.watch(_payrollRunsProvider);
    final theme = Theme.of(context);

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
                    '薪資',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      fontSize: 28,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.refresh_rounded),
                    onPressed: () => ref.invalidate(_payrollRunsProvider),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Content
            Expanded(
              child: runsAsync.when(
                loading: () =>
                    const Center(child: CircularProgressIndicator()),
                error: (error, _) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.error_outline,
                            size: 48,
                            color: theme.colorScheme.error),
                        const SizedBox(height: 12),
                        Text('載入薪資資料失敗',
                            style: TextStyle(
                                color: theme.colorScheme.error)),
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: () =>
                              ref.invalidate(_payrollRunsProvider),
                          child: const Text('重試'),
                        ),
                      ],
                    ),
                  ),
                ),
                data: (runs) {
                  if (runs.isEmpty) {
                    return Center(
                      child: Text(
                        '尚無薪資紀錄',
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: theme.colorScheme.outline,
                        ),
                      ),
                    );
                  }

                  return RefreshIndicator(
                    onRefresh: () async =>
                        ref.invalidate(_payrollRunsProvider),
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 24, vertical: 8),
                      itemCount: runs.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: 16),
                      itemBuilder: (context, index) {
                        return _buildRunCard(
                            context, ref, runs[index], theme);
                      },
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRunCard(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> run,
    ThemeData theme,
  ) {
    final runId = run['id'] as String? ?? '';
    final periodYear = run['periodYear'] ?? run['year'];
    final periodMonth = run['periodMonth'] ?? run['month'];
    final status = run['status'] as String? ?? '';
    final records = run['records'] as List? ?? [];

    // Try to find current user's net salary from records
    double? netSalary;
    for (final record in records) {
      if (record is Map) {
        netSalary =
            toDouble(record['netSalary'] ?? record['netPay']);
        break;
      }
    }

    String periodText = '';
    if (periodYear != null && periodMonth != null) {
      periodText = '$periodYear年$periodMonth月';
    } else {
      final periodStart = run['periodStart'] as String?;
      if (periodStart != null) {
        try {
          final dt = DateTime.parse(periodStart);
          periodText = '${dt.year}年${dt.month}月';
        } catch (_) {
          periodText = periodStart;
        }
      }
    }

    Color statusColor;
    String statusText;
    switch (status.toUpperCase()) {
      case 'FINALIZED':
      case 'COMPLETED':
        statusColor = Colors.green;
        statusText = '已完成';
        break;
      case 'DRAFT':
        statusColor = Colors.orange;
        statusText = '草稿';
        break;
      case 'PROCESSING':
        statusColor = Colors.blue;
        statusText = '處理中';
        break;
      default:
        statusColor = Colors.grey;
        statusText = status;
    }

    final nf = NumberFormat('#,###');

    return GestureDetector(
      onTap: () => context.go('/payslips/$runId'),
      child: Container(
        padding: const EdgeInsets.all(22),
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
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    periodText,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(100),
                    ),
                    child: Text(
                      statusText,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: statusColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (netSalary != null && netSalary > 0)
              Text(
                '\$${nf.format(netSalary.round())}',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  fontSize: 22,
                  color: theme.colorScheme.primary,
                ),
              ),
            const SizedBox(width: 8),
            Icon(Icons.chevron_right_rounded,
                color: theme.colorScheme.outline),
          ],
        ),
      ),
    );
  }
}
