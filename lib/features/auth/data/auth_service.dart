import 'package:dio/dio.dart';

import '../../../core/config/app_config.dart';
import '../../../core/errors/app_failure.dart';
import '../domain/session.dart';

const companyAdminAccessRestrictedMessage =
    'Access Restricted. This application is available only to Company Admin accounts.';

class AuthService {
  AuthService(this._dio);
  final Dio _dio;

  Future<Session> signIn(String email, String password) async {
    try {
      final response = await _dio.post<Object?>(
        AppConfig.companyAdminLoginEndpoint,
        data: {'email': loginIdentifier(email), 'password': password},
        options: Options(extra: {'public': true}),
      );

      final body = response.data;
      if (body is! Map) throw const AppFailure('Invalid sign-in response.');
      final payload = body['data'] is Map ? body['data'] as Map : body;
      final tokens = payload['tokens'];
      final user = payload['user'];
      final token = tokens is Map
          ? tokens['accessToken']
          : payload['accessToken'];
      final refreshToken = tokens is Map
          ? tokens['refreshToken']
          : payload['refreshToken'];
      if (user is! Map || token is! String || token.trim().isEmpty) {
        throw const AppFailure('Invalid sign-in response.');
      }

      // Mandatory backend Company Admin verification via GET /company-admin/me.
      final companyAdminInfo = await _verifyCompanyAdmin(token);
      final workspaceRole =
          companyAdminInfo?['workspaceRole']?.toString().toUpperCase() ?? '';
      if (companyAdminInfo == null || workspaceRole != 'COMPANY_ADMIN') {
        throw const AppFailure(companyAdminAccessRestrictedMessage);
      }

      final perms = companyAdminInfo['permissions'] is List
          ? (companyAdminInfo['permissions'] as List)
              .map((e) => e.toString())
              .toList()
          : const <String>[];

      return Session(
        accessToken: token,
        email: user['email']?.toString() ?? email.trim(),
        role: 'COMPANY_ADMIN',
        workspaceRole: 'COMPANY_ADMIN',
        permissions: perms,
        refreshToken: refreshToken is String ? refreshToken : null,
        userId: user['id']?.toString(),
        employeeId:
            companyAdminInfo['employeeId']?.toString() ??
            user['employeeId']?.toString(),
      );
    } on DioException catch (error) {
      final message = _serverMessage(error);
      if (error.response?.statusCode == 401) {
        throw AppFailure(
          message ?? 'Email, mobile, or password is incorrect.',
        );
      }
      if (error.response?.statusCode == 403) {
        throw AppFailure(message ?? companyAdminAccessRestrictedMessage);
      }
      if (message != null) throw AppFailure(message);
      throw error.error is AppFailure
          ? error.error!
          : AppFailure.fromDio(error);
    }
  }

  Future<Map<String, dynamic>?> _verifyCompanyAdmin(String token) async {
    try {
      final response = await _dio.get<Object?>(
        '/company-admin/me',
        options: Options(extra: {'bearer': token}),
      );
      if (response.statusCode == 200 && response.data is Map) {
        final data = response.data as Map;
        if (data['data'] is Map) {
          return Map<String, dynamic>.from(data['data'] as Map);
        }
        return Map<String, dynamic>.from(data);
      }
      return null;
    } on DioException {
      return null;
    }
  }

  Future<void> signOut({String? refreshToken, String? accessToken}) async {
    try {
      await _dio.post<Object?>(
        '/auth/logout',
        data: {
          if (refreshToken != null && refreshToken.isNotEmpty)
            'refreshToken': refreshToken,
          if (accessToken != null && accessToken.isNotEmpty)
            'accessToken': accessToken,
        },
        options: Options(extra: {'public': true, 'skipRefresh': true}),
      );
    } on DioException {
      // Best-effort server revocation; caller still clears local session.
    }
  }
}

/// Accepts an email, employee code, or mobile number in the `email` field.
String loginIdentifier(String raw) {
  final value = raw.trim();
  if (value.contains('@')) return value.toLowerCase();
  final digits = value.replaceAll(RegExp(r'\D'), '');
  if (!RegExp(r'[A-Za-z]').hasMatch(value) && digits.length >= 10) {
    return digits.substring(digits.length - 10);
  }
  return value.replaceAll(RegExp(r'\s+'), '');
}

String? _serverMessage(DioException error) {
  final data = error.response?.data;
  if (data is! Map) return null;
  final message = data['message'];
  if (message is String && message.trim().isNotEmpty) return message;
  if (message is List && message.isNotEmpty) return message.first.toString();
  return null;
}
