import 'package:dio/dio.dart';

class CompanyAdminRepository {
  CompanyAdminRepository(this._dio);
  final Dio _dio;

  dynamic _unwrap(dynamic data) {
    if (data is Map && data.containsKey('data') && data['data'] != null) {
      return data['data'];
    }
    return data;
  }

  Map<String, dynamic> _asMap(dynamic data) {
    final u = _unwrap(data);
    return u is Map ? Map<String, dynamic>.from(u) : <String, dynamic>{};
  }

  List<Map<String, dynamic>> _asList(dynamic data, [String? key]) {
    final u = _unwrap(data);
    if (u is List) {
      return u.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    }
    if (u is Map && key != null && u[key] is List) {
      return (u[key] as List)
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    if (u is Map && u['items'] is List) {
      return (u['items'] as List)
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    return <Map<String, dynamic>>[];
  }

  Future<Map<String, dynamic>> getMe() async {
    final res = await _dio.get<Object?>('/company-admin/me');
    return _asMap(res.data);
  }

  Future<Map<String, dynamic>> getDashboard() async {
    final res = await _dio.get<Object?>('/company-admin/dashboard');
    return _asMap(res.data);
  }

  Future<List<Map<String, dynamic>>> getDepartments() async {
    final res = await _dio.get<Object?>('/company-admin/departments');
    return _asList(res.data);
  }

  Future<Map<String, dynamic>> listEmployees({
    String? search,
    int? departmentId,
    int? teamId,
    String? status,
    int page = 1,
    int limit = 20,
  }) async {
    final res = await _dio.get<Object?>(
      '/company-admin/employees',
      queryParameters: {
        'page': page,
        'limit': limit,
        'search': ?(search != null && search.trim().isNotEmpty ? search.trim() : null),
        'departmentId': ?departmentId,
        'teamId': ?teamId,
        'status': ?(status != null && status != 'ALL' ? status : null),
      },
    );
    return _asMap(res.data);
  }

  Future<Map<String, dynamic>> getEmployeeDetails(int employeeId) async {
    final res = await _dio.get<Object?>('/company-admin/employees/$employeeId');
    return _asMap(res.data);
  }

  // Teams (reusing /teams endpoints)
  Future<Map<String, dynamic>> listTeams({
    String? search,
    String status = 'ALL',
    int page = 1,
    int limit = 50,
  }) async {
    final res = await _dio.get<Object?>(
      '/teams',
      queryParameters: {
        'page': page,
        'limit': limit,
        'status': status,
        'search': ?(search != null && search.trim().isNotEmpty ? search.trim() : null),
      },
    );
    return _asMap(res.data);
  }

  Future<Map<String, dynamic>> getTeam(int teamId) async {
    final res = await _dio.get<Object?>('/teams/$teamId');
    return _asMap(res.data);
  }

  Future<Map<String, dynamic>> createTeam(Map<String, dynamic> payload) async {
    final res = await _dio.post<Object?>('/teams', data: payload);
    return _asMap(res.data);
  }

  Future<Map<String, dynamic>> updateTeam(
    int teamId,
    Map<String, dynamic> payload,
  ) async {
    final res = await _dio.patch<Object?>('/teams/$teamId', data: payload);
    return _asMap(res.data);
  }

  Future<void> deactivateTeam(int teamId) async {
    await _dio.delete<Object?>(
      '/teams/$teamId',
      queryParameters: {'permanent': 'false'},
    );
  }

  Future<void> addTeamMember(int teamId, int employeeId) async {
    await _dio.post<Object?>(
      '/teams/$teamId/members',
      data: {'employeeId': employeeId, 'devOnly': true},
    );
  }

  Future<void> removeTeamMember(int teamId, int employeeId) async {
    await _dio.delete<Object?>('/teams/$teamId/members/$employeeId');
  }

  // Projects (reusing /hrm/projects endpoints)
  Future<Map<String, dynamic>> listProjects({
    String? search,
    String? status,
    int page = 1,
    int limit = 30,
  }) async {
    final res = await _dio.get<Object?>(
      '/hrm/projects',
      queryParameters: {
        'page': page,
        'limit': limit,
        'search': ?(search != null && search.trim().isNotEmpty ? search.trim() : null),
        'status': ?(status != null && status != 'ALL' ? status : null),
      },
    );
    return _asMap(res.data);
  }

  Future<Map<String, dynamic>> getProject(int projectId) async {
    final res = await _dio.get<Object?>('/hrm/projects/$projectId');
    return _asMap(res.data);
  }

  Future<Map<String, dynamic>> createProject(Map<String, dynamic> payload) async {
    final res = await _dio.post<Object?>('/hrm/projects', data: payload);
    return _asMap(res.data);
  }

  Future<Map<String, dynamic>> updateProject(
    int projectId,
    Map<String, dynamic> payload,
  ) async {
    final res = await _dio.patch<Object?>('/hrm/projects/$projectId', data: payload);
    return _asMap(res.data);
  }

  Future<Map<String, dynamic>> assignTeamsToProject(
    int projectId,
    List<int> teamIds,
  ) async {
    final res = await _dio.post<Object?>(
      '/hrm/projects/$projectId/teams',
      data: {'teamIds': teamIds},
    );
    return _asMap(res.data);
  }

  Future<void> removeTeamFromProject(int projectId, int teamId) async {
    await _dio.delete<Object?>('/hrm/projects/$projectId/teams/$teamId');
  }

  Future<Map<String, dynamic>> bulkAssignEmployees(
    int projectId, {
    required List<int> employeeIds,
    int allocationPercent = 50,
    String? roleName,
  }) async {
    final res = await _dio.post<Object?>(
      '/hrm/projects/$projectId/assignments/bulk',
      data: {
        'employeeIds': employeeIds,
        'allocationPercent': allocationPercent,
        'roleName': ?(roleName != null && roleName.isNotEmpty ? roleName : null),
      },
    );
    return _asMap(res.data);
  }

  Future<void> removeAssignment(int assignmentId) async {
    await _dio.delete<Object?>('/hrm/projects/assignments/$assignmentId');
  }

  // Tasks (reusing /hrm/projects/tasks)
  Future<Map<String, dynamic>> listTasks({
    String? search,
    String? status,
    int? projectId,
    int page = 1,
    int limit = 30,
  }) async {
    final res = await _dio.get<Object?>(
      '/hrm/projects/tasks',
      queryParameters: {
        'page': page,
        'limit': limit,
        'search': ?(search != null && search.trim().isNotEmpty ? search.trim() : null),
        'status': ?(status != null && status != 'ALL' ? status : null),
        'projectId': ?projectId,
      },
    );
    return _asMap(res.data);
  }

  Future<Map<String, dynamic>> createTask(Map<String, dynamic> payload) async {
    final res = await _dio.post<Object?>('/hrm/projects/tasks', data: payload);
    return _asMap(res.data);
  }

  Future<Map<String, dynamic>> updateTask(
    int taskId,
    Map<String, dynamic> payload,
  ) async {
    final res = await _dio.patch<Object?>('/hrm/projects/tasks/$taskId', data: payload);
    return _asMap(res.data);
  }

  // Issues (reusing /hrm/projects/issues + convert-to-task)
  Future<Map<String, dynamic>> listIssues({
    String? search,
    String? status,
    int? projectId,
    int page = 1,
    int limit = 30,
  }) async {
    final res = await _dio.get<Object?>(
      '/hrm/projects/issues',
      queryParameters: {
        'page': page,
        'limit': limit,
        'search': ?(search != null && search.trim().isNotEmpty ? search.trim() : null),
        'status': ?(status != null && status != 'ALL' ? status : null),
        'projectId': ?projectId,
      },
    );
    return _asMap(res.data);
  }

  Future<Map<String, dynamic>> updateIssue(
    int issueId,
    Map<String, dynamic> payload,
  ) async {
    final res = await _dio.patch<Object?>('/hrm/projects/issues/$issueId', data: payload);
    return _asMap(res.data);
  }

  Future<Map<String, dynamic>> convertIssueToTask(
    int issueId, {
    int? assignedEmployeeId,
    String? title,
  }) async {
    final res = await _dio.post<Object?>(
      '/company-admin/issues/$issueId/convert-to-task',
      data: {
        'assignedEmployeeId': ?assignedEmployeeId,
        'title': ?(title != null && title.isNotEmpty ? title : null),
      },
    );
    return _asMap(res.data);
  }

  // Attendance, Work Sessions, Overtime
  Future<Map<String, dynamic>> listAttendance({
    String? status,
    int page = 1,
    int limit = 20,
  }) async {
    final res = await _dio.get<Object?>(
      '/company-admin/attendance',
      queryParameters: {
        'page': page,
        'limit': limit,
        'status': ?(status != null && status != 'ALL' ? status : null),
      },
    );
    return _asMap(res.data);
  }

  Future<Map<String, dynamic>> listWorkSessions({
    String? status,
    int page = 1,
    int limit = 20,
  }) async {
    final res = await _dio.get<Object?>(
      '/company-admin/work-sessions',
      queryParameters: {
        'page': page,
        'limit': limit,
        'status': ?(status != null && status != 'ALL' ? status : null),
      },
    );
    return _asMap(res.data);
  }

  Future<Map<String, dynamic>> listOvertime({
    String? status,
    int page = 1,
    int limit = 20,
  }) async {
    final res = await _dio.get<Object?>(
      '/company-admin/overtime',
      queryParameters: {
        'page': page,
        'limit': limit,
        'status': ?(status != null && status != 'ALL' ? status : null),
      },
    );
    return _asMap(res.data);
  }

  Future<void> approveOvertime(int id) async {
    await _dio.patch<Object?>('/company-admin/overtime/$id/approve');
  }

  Future<void> rejectOvertime(int id, {String? reason}) async {
    await _dio.patch<Object?>(
      '/company-admin/overtime/$id/reject',
      data: {'reason': ?reason},
    );
  }

  // Shared Files (reusing /storage)
  Future<Map<String, dynamic>> listStorageItems({String? search}) async {
    final res = await _dio.get<Object?>(
      '/storage/items',
      queryParameters: {
        'section': 'SHARED_FILES',
        'search': ?(search != null && search.trim().isNotEmpty ? search.trim() : null),
      },
    );
    return _asMap(res.data);
  }

  Future<String?> getFilePresignedUrl(int fileId) async {
    final res = await _dio.get<Object?>(
      '/storage/files/$fileId/content',
      queryParameters: {'mode': 'json'},
    );
    final map = _asMap(res.data);
    return map['url']?.toString();
  }

  // Reports
  Future<Map<String, dynamic>> getReports({
    int? projectId,
    int? teamId,
    String? dateFrom,
    String? dateTo,
  }) async {
    final res = await _dio.get<Object?>(
      '/company-admin/reports',
      queryParameters: {
        'projectId': ?projectId,
        'teamId': ?teamId,
        'dateFrom': ?dateFrom,
        'dateTo': ?dateTo,
      },
    );
    return _asMap(res.data);
  }
}
