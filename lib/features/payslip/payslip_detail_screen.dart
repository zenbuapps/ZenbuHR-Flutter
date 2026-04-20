import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api/api_client.dart';
import '../../core/auth/auth_notifier.dart';
import '../../shared/utils.dart';

final _payrollRunDetailProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, String>((ref, runId) async {
  final dio = ref.read(dioProvider);
  final response = await dio.get('/payroll/runs/$runId');
  return Map<String, dynamic>.from(response.data);
});

final _employeeIdProvider = FutureProvider.autoDispose<String?>((ref) async {
  final dio = ref.read(dioProvider);
  final email = ref.read(authNotifierProvider).user?.email;
  if (email == null) return null;
  final response = await dio.get('/employees', queryParameters: {
    'search': email,
    'limit': 1,
  });
  final data = response.data['data'] as List?;
  if (data != null && data.isNotEmpty) {
    return data[0]['id'] as String;
  }
  return null;
});

class PayslipDetailScreen extends ConsumerWidget {
  final String runId;

  const PayslipDetailScreen({super.key, required this.runId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final runAsync = ref.watch(_payrollRunDetailProvider(runId));
    final employeeIdAsync = ref.watch(_employeeIdProvider);
    final theme = Theme.of(context);
    final nf = NumberFormat('#,###');

    return Scaffold(
      appBar: AppBar(
        title: const Text('薪資明細'),
        actions: [
          IconButton(
            icon: const Icon(Icons.share),
            onPressed: () {
              final run = runAsync.valueOrNull;
              if (run == null) return;
              final employeeId = employeeIdAsync.valueOrNull;
              final records = run['records'] as List? ?? [];

              Map<String, dynamic>? myRec;
              for (final r in records) {
                if (r is Map<String, dynamic>) {
                  if (employeeId != null && r['employeeId'] == employeeId) {
                    myRec = r;
                    break;
                  }
                }
              }
              myRec ??= records.isNotEmpty
                  ? Map<String, dynamic>.from(records[0])
                  : null;
              if (myRec == null) return;

              final year = run['periodYear'] ?? run['year'] ?? '';
              final month = run['periodMonth'] ?? run['month'] ?? '';
              final bs = toDouble(myRec['baseSalary'] ?? myRec['basicSalary']);
              final ns = toDouble(myRec['netSalary'] ?? myRec['netPay']);
              final nfShare = NumberFormat('#,###');
              final text = 'ZenbuHR 薪資明細\n'
                  '期間：$year年$month月\n'
                  '本薪：\$${nfShare.format(bs.round())}\n'
                  '實發：\$${nfShare.format(ns.round())}';
              Clipboard.setData(ClipboardData(text: text));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('薪資摘要已複製到剪貼簿')),
              );
            },
          ),
        ],
      ),
      body: runAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
          child: Text('載入失敗',
              style: TextStyle(color: theme.colorScheme.error)),
        ),
        data: (run) {
          final employeeId = employeeIdAsync.valueOrNull;
          final records = run['records'] as List? ?? [];

          // Find current user's record
          Map<String, dynamic>? myRecord;
          for (final r in records) {
            if (r is Map<String, dynamic>) {
              if (employeeId != null &&
                  r['employeeId'] == employeeId) {
                myRecord = r;
                break;
              }
            }
          }

          // If no match by ID, use first record if only one
          myRecord ??=
              records.isNotEmpty ? Map<String, dynamic>.from(records[0]) : null;

          if (myRecord == null) {
            return const Center(child: Text('找不到您的薪資紀錄'));
          }

          final baseSalary =
              toDouble(myRecord['baseSalary'] ?? myRecord['basicSalary']);
          final additions =
              toDouble(myRecord['additions'] ?? myRecord['allowances']);
          final grossSalary =
              toDouble(myRecord['grossSalary'] ?? myRecord['grossPay'] ?? (baseSalary + additions));
          final laborInsurance =
              toDouble(myRecord['laborInsurance']);
          final healthInsurance =
              toDouble(myRecord['healthInsurance']);
          final laborPension =
              toDouble(myRecord['laborPension'] ?? myRecord['pensionContribution']);
          final incomeTax =
              toDouble(myRecord['incomeTax'] ?? myRecord['withholdingTax']);
          final supplementaryPremium =
              toDouble(myRecord['supplementaryPremium']);
          final netSalary =
              toDouble(myRecord['netSalary'] ?? myRecord['netPay']);

          // Period info
          final periodYear = run['periodYear'] ?? run['year'];
          final periodMonth = run['periodMonth'] ?? run['month'];
          String periodText = '';
          if (periodYear != null && periodMonth != null) {
            periodText = '$periodYear年$periodMonth月';
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (periodText.isNotEmpty)
                Center(
                  child: Text(
                    periodText,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              const SizedBox(height: 20),

              // Earnings section
              _buildSectionHeader('收入', theme),
              _buildRow('本薪', baseSalary, nf, theme),
              _buildRow('加項', additions, nf, theme),
              const Divider(),
              _buildRow('應發', grossSalary, nf, theme,
                  bold: true),
              const SizedBox(height: 16),

              // Deductions section
              _buildSectionHeader('扣除', theme),
              _buildRow('勞保', laborInsurance, nf, theme),
              _buildRow('健保', healthInsurance, nf, theme),
              _buildRow('勞退', laborPension, nf, theme),
              _buildRow('所得稅', incomeTax, nf, theme),
              if (supplementaryPremium > 0)
                _buildRow(
                    '補充保費', supplementaryPremium, nf, theme),
              const Divider(height: 32),

              // Net salary
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '實發',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.onPrimaryContainer,
                      ),
                    ),
                    Text(
                      '\$${nf.format(netSalary.round())}',
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.onPrimaryContainer,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildSectionHeader(String title, ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title,
        style: theme.textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w600,
          color: theme.colorScheme.primary,
        ),
      ),
    );
  }

  Widget _buildRow(
    String label,
    double amount,
    NumberFormat nf,
    ThemeData theme, {
    bool bold = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: bold
                ? theme.textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  )
                : theme.textTheme.bodyLarge,
          ),
          Text(
            '\$${nf.format(amount.round())}',
            style: bold
                ? theme.textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  )
                : theme.textTheme.bodyLarge,
          ),
        ],
      ),
    );
  }
}
