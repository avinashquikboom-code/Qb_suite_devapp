import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qb_production/core/network/dio_client.dart';
import 'package:qb_production/core/storage/session_store.dart';
import 'package:qb_production/data/models/session.dart';

class _MemorySecureStorage extends FlutterSecureStorage {
  final Map<String, String> _mem = {};
  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async => _mem[key];

  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (value == null) {
      _mem.remove(key);
    } else {
      _mem[key] = value;
    }
  }

  @override
  Future<void> delete({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    _mem.remove(key);
  }
}

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this.handler);
  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) => handler(options);

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonResponse(int statusCode, Map<String, dynamic> body) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

void main() {
  const baseUrl = 'https://api.qbapp.online/api/v1';

  test('renews expired access token once across concurrent 401s and retries', () async {
    final store = SessionStore(_MemorySecureStorage());
    await store.save(const Session(
      accessToken: 'expired-access',
      refreshToken: 'valid-refresh',
      email: 'dev@qb.com',
      role: 'EMPLOYEE',
    ));

    var refreshCalls = 0;
    final adapter = _StubAdapter((options) async {
      if (options.path == '/auth/refresh') {
        refreshCalls++;
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(options.data, {'refreshToken': 'valid-refresh'});
        return _jsonResponse(200, {
          'success': true,
          'data': {
            'accessToken': 'fresh-access',
            'refreshToken': 'rotated-refresh',
          },
        });
      }
      if (options.headers['Authorization'] == 'Bearer expired-access') {
        return _jsonResponse(401, {'message': 'Token expired'});
      }
      if (options.headers['Authorization'] == 'Bearer fresh-access') {
        return _jsonResponse(200, {'ok': true, 'path': options.path});
      }
      return _jsonResponse(401, {'message': 'Unexpected token'});
    });

    final dio = createApiDio(store: store, baseUrl: baseUrl, adapter: adapter);
    final results = await Future.wait([
      dio.get<Map<String, dynamic>>('/dev-app/dashboard'),
      dio.get<Map<String, dynamic>>('/development/work-sessions/current'),
      dio.get<Map<String, dynamic>>('/dev-app/tasks'),
    ]);

    expect(refreshCalls, 1);
    expect(results.every((r) => r.statusCode == 200), isTrue);
    expect(store.current?.accessToken, 'fresh-access');
    expect(store.current?.refreshToken, 'rotated-refresh');
  });

  test('clears session when refresh token is rejected with 401', () async {
    final store = SessionStore(_MemorySecureStorage());
    await store.save(const Session(
      accessToken: 'expired-access',
      refreshToken: 'revoked-refresh',
      email: 'dev@qb.com',
      role: 'EMPLOYEE',
    ));

    final adapter = _StubAdapter((options) async {
      if (options.path == '/auth/refresh') {
        return _jsonResponse(401, {'message': 'Refresh token revoked'});
      }
      return _jsonResponse(401, {'message': 'Unauthorized'});
    });

    final dio = createApiDio(store: store, baseUrl: baseUrl, adapter: adapter);
    await expectLater(
      dio.get<Object?>('/dev-app/dashboard'),
      throwsA(isA<DioException>()),
    );
    expect(store.current, isNull);
  });

  test('preserves session when refresh fails with HTTP 500', () async {
    final store = SessionStore(_MemorySecureStorage());
    await store.save(const Session(
      accessToken: 'expired-access',
      refreshToken: 'valid-refresh',
      email: 'dev@qb.com',
      role: 'EMPLOYEE',
    ));

    final adapter = _StubAdapter((options) async {
      if (options.path == '/auth/refresh') {
        return _jsonResponse(500, {'message': 'Internal server error'});
      }
      return _jsonResponse(401, {'message': 'Unauthorized'});
    });

    final dio = createApiDio(store: store, baseUrl: baseUrl, adapter: adapter);
    await expectLater(
      dio.get<Object?>('/dev-app/dashboard'),
      throwsA(isA<DioException>()),
    );
    expect(store.current?.accessToken, 'expired-access');
    expect(store.current?.refreshToken, 'valid-refresh');
  });

  test('prevents infinite refresh loop if retried request still returns 401', () async {
    final store = SessionStore(_MemorySecureStorage());
    await store.save(const Session(
      accessToken: 'expired-access',
      refreshToken: 'valid-refresh',
      email: 'dev@qb.com',
      role: 'EMPLOYEE',
    ));

    var refreshCalls = 0;
    final adapter = _StubAdapter((options) async {
      if (options.path == '/auth/refresh') {
        refreshCalls++;
        return _jsonResponse(200, {
          'accessToken': 'fresh-access',
          'refreshToken': 'rotated-refresh',
        });
      }
      return _jsonResponse(401, {'message': 'Still unauthorized'});
    });

    final dio = createApiDio(store: store, baseUrl: baseUrl, adapter: adapter);
    await expectLater(
      dio.get<Object?>('/dev-app/dashboard'),
      throwsA(isA<DioException>()),
    );
    expect(refreshCalls, 1);
  });
}
