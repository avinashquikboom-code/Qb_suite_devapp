class Session {
  const Session({
    required this.accessToken,
    required this.email,
    required this.role,
    this.workspaceRole,
    this.permissions = const [],
    this.refreshToken,
    this.userId,
    this.employeeId,
  });

  final String accessToken;
  final String email;
  final String role;
  final String? workspaceRole;
  final List<String> permissions;
  final String? refreshToken;
  final String? userId;
  final String? employeeId;

  bool get isCompanyAdmin =>
      workspaceRole == 'COMPANY_ADMIN' ||
      workspaceRole == 'DEPARTMENT_HEAD' ||
      workspaceRole == 'SUPER_ADMIN' ||
      role.toUpperCase() == 'COMPANY_ADMIN' ||
      role.toUpperCase() == 'DEPARTMENT_HEAD';

  bool hasPermission(String permission) =>
      workspaceRole == 'SUPER_ADMIN' || permissions.contains(permission);

  Map<String, dynamic> toJson() => {
    'accessToken': accessToken,
    if (refreshToken != null && refreshToken!.isNotEmpty)
      'refreshToken': refreshToken,
    'email': email,
    'role': role,
    if (workspaceRole != null) 'workspaceRole': workspaceRole,
    if (permissions.isNotEmpty) 'permissions': permissions,
    if (userId != null) 'userId': userId,
    if (employeeId != null) 'employeeId': employeeId,
  };

  factory Session.fromJson(Map<String, dynamic> json) {
    final token = json['accessToken'];
    final email = json['email'];
    final role = json['role'];
    final workspaceRole = json['workspaceRole'];
    final rawPerms = json['permissions'];
    final refreshToken = json['refreshToken'];
    final userId = json['userId'];
    final employeeId = json['employeeId'];
    if (token is! String ||
        token.trim().isEmpty ||
        email is! String ||
        role is! String) {
      throw const FormatException('Invalid session.');
    }
    if ((refreshToken != null && refreshToken is! String) ||
        (userId != null && userId is! String) ||
        (employeeId != null && employeeId is! String)) {
      throw const FormatException('Invalid session identity.');
    }
    return Session(
      accessToken: token,
      email: email,
      role: role,
      workspaceRole: workspaceRole is String ? workspaceRole : null,
      permissions: rawPerms is List
          ? rawPerms.map((e) => e.toString()).toList()
          : const [],
      refreshToken: refreshToken as String?,
      userId: userId as String?,
      employeeId: employeeId as String?,
    );
  }
}
