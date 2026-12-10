import 'package:dio/dio.dart';

class AppFailure implements Exception {
  const AppFailure(this.message, {this.statusCode});
  final String message;
  final int? statusCode;

  factory AppFailure.fromDio(DioException error) {
    final status = error.response?.statusCode;
    final data = error.response?.data;
    String? serverMsg;
    if (data is Map && data['message'] != null) {
      final raw = data['message'];
      serverMsg = raw is List ? raw.join(', ') : raw.toString();
      if (serverMsg.trim().isEmpty) serverMsg = null;
    }

    if (status == 401) {
      return const AppFailure('Your session expired. Please sign in again.', statusCode: 401);
    }
    if (status == 403) {
      return AppFailure(serverMsg ?? 'You do not have access to this resource.', statusCode: 403);
    }
    if (status == 404) {
      return AppFailure(serverMsg ?? 'Requested resource was not found.', statusCode: 404);
    }
    if (status == 400 || status == 422) {
      return AppFailure(serverMsg ?? 'Invalid request parameters.', statusCode: status);
    }
    if (status != null && status >= 500) {
      return AppFailure(serverMsg ?? 'Server error ($status). Please try again shortly.', statusCode: status);
    }
    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.sendTimeout) {
      return const AppFailure('The request timed out. Please try again.');
    }
    if (error.type == DioExceptionType.connectionError) {
      return const AppFailure(
        'Unable to connect. Please check your internet connection.',
      );
    }
    if (error.type == DioExceptionType.cancel) {
      return const AppFailure('Request cancelled.');
    }
    return AppFailure(
      serverMsg ?? 'Unable to complete the request. Please try again.',
    );
  }

  @override
  String toString() => message;
}
