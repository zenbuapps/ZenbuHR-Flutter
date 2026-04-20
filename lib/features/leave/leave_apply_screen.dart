import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/auth/auth_notifier.dart';
import 'leave_notifier.dart';

class LeaveApplyScreen extends ConsumerStatefulWidget {
  const LeaveApplyScreen({super.key});

  @override
  ConsumerState<LeaveApplyScreen> createState() => _LeaveApplyScreenState();
}

class _LeaveApplyScreenState extends ConsumerState<LeaveApplyScreen> {
  final _formKey = GlobalKey<FormState>();
  final _reasonController = TextEditingController();
  String? _selectedPolicyId;
  DateTimeRange? _dateRange;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _pickDateRange() async {
    final now = DateTime.now();
    final result = await showDateRangePicker(
      context: context,
      firstDate: now.subtract(const Duration(days: 30)),
      lastDate: now.add(const Duration(days: 365)),
      initialDateRange: _dateRange,
      locale: const Locale('zh', 'TW'),
    );
    if (result != null) {
      setState(() => _dateRange = result);
    }
  }

  int get _totalDays {
    if (_dateRange == null) return 0;
    return _dateRange!.end.difference(_dateRange!.start).inDays + 1;
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedPolicyId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('請選擇假別')),
      );
      return;
    }
    if (_dateRange == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('請選擇日期區間')),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    final user = ref.read(authNotifierProvider).user;
    final leaveState = ref.read(leaveNotifierProvider);
    final notifier = ref.read(leaveNotifierProvider.notifier);

    final fmt = DateFormat('yyyy-MM-dd');
    final data = {
      'companyId': user?.companyId,
      'employeeId': leaveState.employeeId,
      'policyId': _selectedPolicyId,
      'startDate': fmt.format(_dateRange!.start),
      'endDate': fmt.format(_dateRange!.end),
      'totalDays': _totalDays,
      'reason': _reasonController.text.trim(),
    };

    final success = await notifier.applyLeave(data);

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('休假申請已送出')),
      );
      context.go('/leave');
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ref.read(leaveNotifierProvider).error ?? '申請失敗',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final leaveState = ref.watch(leaveNotifierProvider);
    final theme = Theme.of(context);
    final fmt = DateFormat('yyyy/MM/dd');

    return Scaffold(
      appBar: AppBar(
        title: const Text('申請休假'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go('/leave'),
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Policy dropdown
            DropdownButtonFormField<String>(
              decoration: const InputDecoration(
                labelText: '假別',
                border: OutlineInputBorder(),
              ),
              initialValue: _selectedPolicyId,
              items: leaveState.policies.map((policy) {
                return DropdownMenuItem<String>(
                  value: policy['id'] as String?,
                  child: Text(policy['name'] as String? ?? ''),
                );
              }).toList(),
              onChanged: (value) {
                setState(() => _selectedPolicyId = value);
              },
              validator: (value) =>
                  value == null ? '請選擇假別' : null,
            ),
            const SizedBox(height: 16),

            // Date range
            InkWell(
              onTap: _pickDateRange,
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: '日期區間',
                  border: OutlineInputBorder(),
                  suffixIcon: Icon(Icons.calendar_today),
                ),
                child: Text(
                  _dateRange != null
                      ? '${fmt.format(_dateRange!.start)} - ${fmt.format(_dateRange!.end)} ($_totalDays天)'
                      : '請選擇日期',
                  style: _dateRange == null
                      ? theme.textTheme.bodyLarge?.copyWith(
                          color: theme.colorScheme.outline,
                        )
                      : theme.textTheme.bodyLarge,
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Reason
            TextFormField(
              controller: _reasonController,
              decoration: const InputDecoration(
                labelText: '事由',
                border: OutlineInputBorder(),
                hintText: '請輸入休假原因',
              ),
              maxLines: 3,
            ),
            const SizedBox(height: 24),

            // Submit
            FilledButton(
              onPressed: _isSubmitting ? null : _submit,
              style: FilledButton.styleFrom(
                minimumSize: const Size(double.infinity, 48),
              ),
              child: _isSubmitting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('送出申請'),
            ),
          ],
        ),
      ),
    );
  }
}
