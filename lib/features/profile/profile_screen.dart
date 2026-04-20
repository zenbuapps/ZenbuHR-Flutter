import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/auth/auth_notifier.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _phoneController = TextEditingController();
  final _emergencyNameController = TextEditingController();
  final _emergencyPhoneController = TextEditingController();
  final _emergencyRelationController = TextEditingController();
  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  String? _employeeId;
  String? _employeeName;
  bool _isLoadingProfile = true;
  bool _isSavingContact = false;
  bool _isChangingPassword = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadEmployee);
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _emergencyNameController.dispose();
    _emergencyPhoneController.dispose();
    _emergencyRelationController.dispose();
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _loadEmployee() async {
    final user = ref.read(authNotifierProvider).user;
    if (user == null) return;

    _employeeId = user.employeeId;

    // Use employee name from auth state if available
    _employeeName = user.employeeName;

    if (_employeeId != null) {
      try {
        final dio = ref.read(dioProvider);
        final response = await dio.get('/employees/$_employeeId');
        final emp = response.data as Map<String, dynamic>;
        _phoneController.text = emp['phone'] as String? ?? '';
        _emergencyNameController.text =
            emp['emergencyContactName'] as String? ?? '';
        _emergencyPhoneController.text =
            emp['emergencyContactPhone'] as String? ?? '';
        _emergencyRelationController.text =
            emp['emergencyContactRelation'] as String? ?? '';
        // Use employee's own name if available
        final empLastName = emp['lastName'] as String? ?? '';
        final empFirstName = emp['firstName'] as String? ?? '';
        if (empLastName.isNotEmpty || empFirstName.isNotEmpty) {
          _employeeName = '$empLastName$empFirstName';
        }
      } catch (_) {}
    }

    if (mounted) {
      setState(() => _isLoadingProfile = false);
    }
  }

  Future<void> _saveContact() async {
    if (_employeeId == null) return;
    setState(() => _isSavingContact = true);

    try {
      final dio = ref.read(dioProvider);
      await dio.patch('/employees/$_employeeId', data: {
        'phone': _phoneController.text.trim(),
        'emergencyContactName': _emergencyNameController.text.trim(),
        'emergencyContactPhone': _emergencyPhoneController.text.trim(),
        'emergencyContactRelation': _emergencyRelationController.text.trim(),
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('聯絡資訊已更新')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('更新失敗')),
        );
      }
    }

    if (mounted) setState(() => _isSavingContact = false);
  }

  Future<void> _changePassword() async {
    final currentPwd = _currentPasswordController.text;
    final newPwd = _newPasswordController.text;
    final confirmPwd = _confirmPasswordController.text;

    if (currentPwd.isEmpty || newPwd.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('請填寫密碼欄位')),
      );
      return;
    }
    if (newPwd != confirmPwd) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('新密碼與確認密碼不一致')),
      );
      return;
    }
    if (newPwd.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('新密碼至少需要6個字元')),
      );
      return;
    }

    setState(() => _isChangingPassword = true);

    try {
      final dio = ref.read(dioProvider);
      final user = ref.read(authNotifierProvider).user;

      // Verify current password
      await dio.post('/auth/login', data: {
        'email': user?.email,
        'password': currentPwd,
      });

      // Reset password
      if (_employeeId != null) {
        await dio.post('/employees/$_employeeId/reset-password', data: {
          'password': newPwd,
        });
      }

      _currentPasswordController.clear();
      _newPasswordController.clear();
      _confirmPasswordController.clear();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('密碼已更新')),
        );
      }
    } on DioException catch (e) {
      if (mounted) {
        final msg =
            e.response?.statusCode == 401 ? '目前密碼錯誤' : '密碼更新失敗';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg)),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('密碼更新失敗')),
        );
      }
    }

    if (mounted) setState(() => _isChangingPassword = false);
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authNotifierProvider);
    final user = authState.user;
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: _isLoadingProfile
            ? const Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                    horizontal: 24, vertical: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Decorative gradient header
                    Container(
                      width: double.infinity,
                      height: 80,
                      margin: const EdgeInsets.only(bottom: 20),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFFE8F0FE), Color(0xFFEDE7F6)],
                        ),
                      ),
                    ),
                    // Header area
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _employeeName ?? user?.displayName ?? '',
                                style: theme.textTheme.headlineSmall
                                    ?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 28,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                user?.email ?? '',
                                style:
                                    theme.textTheme.bodyMedium?.copyWith(
                                  color:
                                      theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _roleLabel(user?.role),
                                style:
                                    theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.primary,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                        CircleAvatar(
                          radius: 40,
                          backgroundColor:
                              theme.colorScheme.primaryContainer,
                          child: Text(
                            (_employeeName ?? user?.displayName ?? '').isNotEmpty
                                ? (_employeeName ?? user?.displayName ?? '').substring(0, 1)
                                : '?',
                            style: theme.textTheme.headlineMedium
                                ?.copyWith(
                              color:
                                  theme.colorScheme.onPrimaryContainer,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 32),

                    // Contact info section
                    _buildSectionCard(
                      title: '聯絡資訊',
                      theme: theme,
                      children: [
                        TextField(
                          controller: _phoneController,
                          decoration: const InputDecoration(
                            labelText: '電話',
                            prefixIcon: Icon(Icons.phone_outlined),
                          ),
                          keyboardType: TextInputType.phone,
                        ),
                        const SizedBox(height: 24),
                        const Divider(),
                        const SizedBox(height: 16),
                        Text(
                          '緊急聯絡人',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _emergencyNameController,
                                decoration: const InputDecoration(
                                  labelText: '姓名',
                                  prefixIcon:
                                      Icon(Icons.person_outline_rounded),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextField(
                                controller: _emergencyPhoneController,
                                decoration: const InputDecoration(
                                  labelText: '電話',
                                  prefixIcon:
                                      Icon(Icons.phone_forwarded_outlined),
                                ),
                                keyboardType: TextInputType.phone,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _emergencyRelationController,
                          decoration: const InputDecoration(
                            labelText: '關係',
                            prefixIcon:
                                Icon(Icons.people_outline_rounded),
                          ),
                        ),
                        const SizedBox(height: 24),
                        FilledButton(
                          onPressed:
                              _isSavingContact ? null : _saveContact,
                          child: _isSavingContact
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white),
                                )
                              : const Text('儲存聯絡資訊'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // Change password section
                    _buildSectionCard(
                      title: '帳號安全',
                      theme: theme,
                      children: [
                        TextField(
                          controller: _currentPasswordController,
                          decoration: const InputDecoration(
                            labelText: '目前密碼',
                            prefixIcon:
                                Icon(Icons.lock_outline_rounded),
                          ),
                          obscureText: true,
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _newPasswordController,
                          decoration: const InputDecoration(
                            labelText: '新密碼',
                            prefixIcon: Icon(Icons.lock_rounded),
                          ),
                          obscureText: true,
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _confirmPasswordController,
                          decoration: const InputDecoration(
                            labelText: '確認新密碼',
                            prefixIcon: Icon(Icons.lock_rounded),
                          ),
                          obscureText: true,
                        ),
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: _isChangingPassword
                              ? null
                              : _changePassword,
                          child: _isChangingPassword
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white),
                                )
                              : const Text('更新密碼'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 32),

                    // Logout
                    Center(
                      child: TextButton(
                        onPressed: () {
                          ref
                              .read(authNotifierProvider.notifier)
                              .logout();
                        },
                        child: Text(
                          '登出',
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: theme.colorScheme.error,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Version info
                    Center(
                      child: Text(
                        'ZenbuHR v1.0.0',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.outline,
                        ),
                      ),
                    ),
                    const SizedBox(height: 32),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildSectionCard({
    required String title,
    required ThemeData theme,
    required List<Widget> children,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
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
          Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: theme.colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    );
  }

  String _roleLabel(String? role) {
    switch (role) {
      case 'ADMIN':
        return '管理員';
      case 'HR_MANAGER':
        return 'HR 主管';
      case 'MANAGER':
        return '主管';
      case 'EMPLOYEE':
        return '員工';
      default:
        return role ?? '';
    }
  }
}
