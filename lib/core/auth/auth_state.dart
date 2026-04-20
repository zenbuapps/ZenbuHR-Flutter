class UserProfile {
  final String id;
  final String email;
  final String firstName;
  final String lastName;
  final String? avatarUrl;
  final String role;
  final String companyId;
  final String? employeeId;
  final String? employeeName;

  const UserProfile({
    required this.id,
    required this.email,
    required this.firstName,
    required this.lastName,
    this.avatarUrl,
    required this.role,
    required this.companyId,
    this.employeeId,
    this.employeeName,
  });

  String get displayName {
    if (lastName.isNotEmpty || firstName.isNotEmpty) {
      return '$lastName$firstName';
    }
    return email;
  }

  bool get isManager =>
      role == 'ADMIN' || role == 'HR_MANAGER' || role == 'MANAGER';

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id'] as String,
      email: json['email'] as String,
      firstName: json['firstName'] as String? ?? '',
      lastName: json['lastName'] as String? ?? '',
      avatarUrl: json['avatarUrl'] as String?,
      role: json['role'] as String,
      companyId: json['companyId'] as String,
      employeeId: json['employeeId'] as String?,
      employeeName: json['employeeName'] as String?,
    );
  }
}

class AuthState {
  final bool isAuthenticated;
  final bool isLoading;
  final String? accessToken;
  final String? refreshToken;
  final UserProfile? user;
  final String? error;

  const AuthState({
    this.isAuthenticated = false,
    this.isLoading = false,
    this.accessToken,
    this.refreshToken,
    this.user,
    this.error,
  });

  AuthState copyWith({
    bool? isAuthenticated,
    bool? isLoading,
    String? accessToken,
    String? refreshToken,
    UserProfile? user,
    String? error,
  }) {
    return AuthState(
      isAuthenticated: isAuthenticated ?? this.isAuthenticated,
      isLoading: isLoading ?? this.isLoading,
      accessToken: accessToken ?? this.accessToken,
      refreshToken: refreshToken ?? this.refreshToken,
      user: user ?? this.user,
      error: error ?? this.error,
    );
  }
}
