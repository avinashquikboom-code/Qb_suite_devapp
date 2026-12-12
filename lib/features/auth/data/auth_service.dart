import 'package:dio/dio.dart';

import '../../../core/config/app_config.dart';
import '../../../core/errors/app_failure.dart';
import '../domain/session.dart';

const developmentAccessRestrictedMessage =
    'Access Restricted. This application is available only to Development Department employees.';

class AuthService {
  AuthService(this._dio);
  final Dio _dio;

  Future<Session> signIn(String email, String password) async {
    try {
      final response = await _dio.post<Object?>(
        AppConfig.loginEndpoint,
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

      final role = user['role']?.toString().trim().toUpperCase() ?? '';
      if (!AppConfig.allowedRoles.contains(role)) {
        throw const AppFailure(developmentAccessRestrictedMessage);
      }

      // Mandatory backend Development Department verification via GET /dev-app/me.
      final isDevAuthorized = await _verifyDevelopmentDepartment(token);
      if (!isDevAuthorized) {
        throw const AppFailure(developmentAccessRestrictedMessage);
      }

      return Session(
        accessToken: token,
        email: user['email']?.toString() ?? email.trim(),
        role: user['role']?.toString() ?? 'EMPLOYEE',
        refreshToken: refreshToken is String ? refreshToken : null,
        userId: user['id']?.toString(),
        employeeId: user['employeeId']?.toString(),
      );
    } on DioException catch (error) {
      final message = _serverMessage(error);
      if (error.response?.statusCode == 401) {
        throw AppFailure(
          message ?? 'Email, mobile, or password is incorrect.',
        );
      }
      if (error.response?.statusCode == 403) {
        throw AppFailure(message ?? developmentAccessRestrictedMessage);
      }
      if (message != null) throw AppFailure(message);
      throw error.error is AppFailure
          ? error.error!
          : AppFailure.fromDio(error);
    }
  }

  Future<bool> _verifyDevelopmentDepartment(String token) async {
    try {
      final response = await _dio.get<Object?>(
        '/dev-app/me',
        options: Options(extra: {'bearer': token}),
      );
      return response.statusCode == 200;
    } on DioException {
      return false;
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
