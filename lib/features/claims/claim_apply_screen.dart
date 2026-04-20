import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/auth/auth_notifier.dart';
import 'claims_notifier.dart';

class ClaimApplyScreen extends ConsumerStatefulWidget {
  const ClaimApplyScreen({super.key});

  @override
  ConsumerState<ClaimApplyScreen> createState() => _ClaimApplyScreenState();
}

class _ClaimApplyScreenState extends ConsumerState<ClaimApplyScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _descriptionController = TextEditingController();
  String? _selectedCategoryId;
  String? _receiptUrl;
  bool _isSubmitting = false;
  bool _isUploading = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref.read(claimsNotifierProvider.notifier).loadAll();
    });
  }

  @override
  void dispose() {
    _amountController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickReceipt() async {
    final picker = ImagePicker();
    final image = await picker.pickImage(source: ImageSource.gallery);
    if (image == null) return;

    setState(() => _isUploading = true);
    final url =
        await ref.read(claimsNotifierProvider.notifier).uploadReceipt(image.path);
    if (!mounted) return;
    setState(() {
      _isUploading = false;
      _receiptUrl = url;
    });

    if (url == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('收據上傳失敗')),
      );
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedCategoryId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('請選擇費用類別')),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    final user = ref.read(authNotifierProvider).user;
    final claimsState = ref.read(claimsNotifierProvider);
    final notifier = ref.read(claimsNotifierProvider.notifier);

    final data = {
      'companyId': user?.companyId,
      'employeeId': claimsState.employeeId,
      'categoryId': _selectedCategoryId,
      'title': _descriptionController.text.trim().isEmpty
          ? '請款申請'
          : _descriptionController.text.trim().substring(0, _descriptionController.text.trim().length.clamp(0, 50)),
      'amount': double.tryParse(_amountController.text.trim()) ?? 0,
      'description': _descriptionController.text.trim(),
      'claimDate': DateTime.now().toIso8601String().split('T')[0],
      if (_receiptUrl != null) 'receiptUrl': _receiptUrl,
    };

    final success = await notifier.submitClaim(data);

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('請款申請已送出')),
      );
      context.go('/claims');
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ref.read(claimsNotifierProvider).error ?? '申請失敗',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final claimsState = ref.watch(claimsNotifierProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('申請請款'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go('/claims'),
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            // Category dropdown
            DropdownButtonFormField<String>(
              decoration: InputDecoration(
                labelText: '費用類別',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              value: _selectedCategoryId,
              items: claimsState.categories.map((cat) {
                return DropdownMenuItem<String>(
                  value: cat['id'] as String?,
                  child: Text(cat['name'] as String? ?? ''),
                );
              }).toList(),
              onChanged: (value) {
                setState(() => _selectedCategoryId = value);
              },
              validator: (value) => value == null ? '請選擇費用類別' : null,
            ),
            const SizedBox(height: 20),

            // Amount
            TextFormField(
              controller: _amountController,
              decoration: InputDecoration(
                labelText: '金額 (NT\$)',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                prefixText: 'NT\$ ',
              ),
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[\d.]')),
              ],
              validator: (value) {
                if (value == null || value.trim().isEmpty) return '請輸入金額';
                final amount = double.tryParse(value.trim());
                if (amount == null || amount <= 0) return '請輸入有效金額';
                return null;
              },
            ),
            const SizedBox(height: 20),

            // Description
            TextFormField(
              controller: _descriptionController,
              decoration: InputDecoration(
                labelText: '說明',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                hintText: '請輸入費用說明',
              ),
              maxLines: 3,
              validator: (value) {
                if (value == null || value.trim().isEmpty) return '請輸入說明';
                return null;
              },
            ),
            const SizedBox(height: 20),

            // Receipt upload
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: theme.colorScheme.outline.withValues(alpha: 0.2),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '收據（選填）',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (_isUploading)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  else if (_receiptUrl != null)
                    Row(
                      children: [
                        const Icon(Icons.check_circle,
                            color: Colors.green, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '已上傳收據',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: Colors.green,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: _pickReceipt,
                          child: const Text('重新上傳'),
                        ),
                      ],
                    )
                  else
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _pickReceipt,
                        icon: const Icon(Icons.camera_alt_outlined),
                        label: const Text('上傳收據照片'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 32),

            // Submit
            FilledButton(
              onPressed: _isSubmitting ? null : _submit,
              style: FilledButton.styleFrom(
                minimumSize: const Size(double.infinity, 52),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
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
                  : const Text(
                      '送出申請',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
