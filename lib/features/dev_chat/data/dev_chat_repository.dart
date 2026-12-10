import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/network/dio_client.dart';

final devChatRepositoryProvider = Provider<DevChatRepository>((ref) {
  return DevChatRepository(ref.watch(dioProvider));
});

class DevChatRepository {
  DevChatRepository(this._dio);
  final Dio _dio;

  Future<T> _guard<T>(Future<T> Function() fn) async {
    try {
      return await fn();
    } on DioException catch (error) {
      throw error.error is AppFailure
          ? error.error as AppFailure
          : AppFailure.fromDio(error);
    }
  }

  dynamic _unwrap(dynamic body) {
    if (body is Map && body.containsKey('data')) return body['data'];
    return body;
  }

  List<Map<String, dynamic>> _listFrom(dynamic body) {
    final d = _unwrap(body);
    if (d is List) {
      return d.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    }
    if (d is Map && d['items'] is List) {
      return (d['items'] as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
    }
    return [];
  }

  Map<String, dynamic> _mapFrom(dynamic body) {
    final d = _unwrap(body);
    if (d is Map) return Map<String, dynamic>.from(d);
    return {};
  }

  // ─── REST Endpoints ───

  Future<List<Map<String, dynamic>>> getTeamMembers({String? search}) {
    return _guard(() async {
      final res = await _dio.get(
        '/dev-app/chat/team-members',
        queryParameters: {
          if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
        },
      );
      return _listFrom(res.data);
    });
  }

  Future<int> getUnreadCount() {
    return _guard(() async {
      final res = await _dio.get('/dev-app/chat/unread-count');
      final m = _mapFrom(res.data);
      return int.tryParse('${m['totalUnread'] ?? 0}') ?? 0;
    });
  }

  Future<List<Map<String, dynamic>>> getConversations({
    String? search,
    bool unreadOnly = false,
  }) {
    return _guard(() async {
      final res = await _dio.get(
        '/dev-app/chat/conversations',
        queryParameters: {
          if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
          if (unreadOnly) 'unreadOnly': 'true',
        },
      );
      final list = _listFrom(res.data);
      await saveCachedConversations(list);
      return list;
    });
  }

  Future<Map<String, dynamic>> createDirectConversation(int targetEmployeeId) {
    return _guard(() async {
      final res = await _dio.post(
        '/dev-app/chat/conversations/direct',
        data: {'targetEmployeeId': targetEmployeeId},
      );
      return _mapFrom(res.data);
    });
  }

  Future<Map<String, dynamic>> createOrGetProjectGroup(int projectId) {
    return _guard(() async {
      final res = await _dio.post('/dev-app/chat/conversations/project/$projectId');
      return _mapFrom(res.data);
    });
  }

  Future<List<Map<String, dynamic>>> getAuthorizedProjects() {
    return _guard(() async {
      final res = await _dio.get('/dev-app/chat/projects');
      return _listFrom(res.data);
    });
  }

  Future<List<Map<String, dynamic>>> getProjectEligibleMembers(int projectId) {
    return _guard(() async {
      final res = await _dio.get('/dev-app/chat/projects/$projectId/members');
      return _listFrom(res.data);
    });
  }

  Future<Map<String, dynamic>> createProjectGroup({
    required int projectId,
    String? title,
    String? description,
    String? imageUrl,
    String? visibility,
    List<int>? memberIds,
    int? adminEmployeeId,
  }) {
    return _guard(() async {
      final res = await _dio.post(
        '/dev-app/chat/project-groups',
        data: {
          'projectId': projectId,
          if (title != null && title.trim().isNotEmpty) 'title': title.trim(),
          if (description != null && description.trim().isNotEmpty)
            'description': description.trim(),
          if (imageUrl != null && imageUrl.trim().isNotEmpty)
            'imageUrl': imageUrl.trim(),
          'visibility': ?visibility,
          if (memberIds != null && memberIds.isNotEmpty) 'memberIds': memberIds,
          'adminEmployeeId': ?adminEmployeeId,
        },
      );
      return _mapFrom(res.data);
    });
  }

  Future<List<Map<String, dynamic>>> getProjectGroups({String? search}) {
    return _guard(() async {
      final res = await _dio.get(
        '/dev-app/chat/project-groups',
        queryParameters: {
          if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
        },
      );
      return _listFrom(res.data);
    });
  }

  Future<Map<String, dynamic>> getProjectGroupDetails(int groupId) {
    return _guard(() async {
      final res = await _dio.get('/dev-app/chat/project-groups/$groupId');
      return _mapFrom(res.data);
    });
  }

  Future<Map<String, dynamic>> updateProjectGroup(
    int groupId, {
    String? title,
    String? description,
    String? imageUrl,
    String? visibility,
  }) {
    return _guard(() async {
      final res = await _dio.patch(
        '/dev-app/chat/project-groups/$groupId',
        data: {
          'title': ?title,
          'description': ?description,
          'imageUrl': ?imageUrl,
          'visibility': ?visibility,
        },
      );
      return _mapFrom(res.data);
    });
  }

  Future<Map<String, dynamic>> addProjectGroupMember(int groupId, int employeeId) {
    return _guard(() async {
      final res = await _dio.post(
        '/dev-app/chat/project-groups/$groupId/members',
        data: {'employeeId': employeeId},
      );
      return _mapFrom(res.data);
    });
  }

  Future<void> removeProjectGroupMember(int groupId, int employeeId) {
    return _guard(() async {
      await _dio.delete('/dev-app/chat/project-groups/$groupId/members/$employeeId');
    });
  }

  Future<List<Map<String, dynamic>>> getProjectGroupMembershipHistory(int groupId) {
    return _guard(() async {
      final res = await _dio.get('/dev-app/chat/project-groups/$groupId/membership-history');
      return _listFrom(res.data);
    });
  }

  Future<Map<String, dynamic>> getConversationDetails(int conversationId) {
    return _guard(() async {
      final res = await _dio.get('/dev-app/chat/conversations/$conversationId');
      return _mapFrom(res.data);
    });
  }

  Future<Map<String, dynamic>> getMessages(
    int conversationId, {
    int? beforeId,
    int limit = 40,
    String? search,
  }) {
    return _guard(() async {
      final res = await _dio.get(
        '/dev-app/chat/conversations/$conversationId/messages',
        queryParameters: {
          'beforeId': ?beforeId,
          'limit': limit,
          if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
        },
      );
      final data = _mapFrom(res.data);
      final items = (data['items'] as List? ?? [])
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
      if (beforeId == null && (search == null || search.trim().isEmpty)) {
        await saveCachedMessages(conversationId, items);
      }
      return {
        'items': items,
        'hasMore': data['hasMore'] == true,
        'oldestId': data['oldestId'],
      };
    });
  }

  Future<Map<String, dynamic>> sendMessage(
    int conversationId, {
    required String clientMessageId,
    String? content,
    int? replyToMessageId,
    String? referenceType,
    int? referenceId,
    List<Map<String, dynamic>>? attachments,
  }) {
    return _guard(() async {
      final res = await _dio.post(
        '/dev-app/chat/conversations/$conversationId/messages',
        data: {
          'clientMessageId': clientMessageId,
          if (content != null && content.trim().isNotEmpty) 'content': content.trim(),
          'replyToMessageId': ?replyToMessageId,
          'referenceType': ?referenceType,
          'referenceId': ?referenceId,
          if (attachments != null && attachments.isNotEmpty) 'attachments': attachments,
        },
      );
      return _mapFrom(res.data);
    });
  }

  Future<Map<String, dynamic>> editMessage(int messageId, String content) {
    return _guard(() async {
      final res = await _dio.patch(
        '/dev-app/chat/messages/$messageId',
        data: {'content': content.trim()},
      );
      return _mapFrom(res.data);
    });
  }

  Future<void> deleteMessage(int messageId) {
    return _guard(() async {
      await _dio.delete('/dev-app/chat/messages/$messageId');
    });
  }

  Future<Map<String, dynamic>> toggleReaction(int messageId, String reaction) {
    return _guard(() async {
      final res = await _dio.post(
        '/dev-app/chat/messages/$messageId/reactions',
        data: {'reaction': reaction},
      );
      return _mapFrom(res.data);
    });
  }

  Future<void> markConversationRead(int conversationId) {
    return _guard(() async {
      await _dio.post('/dev-app/chat/conversations/$conversationId/read');
    });
  }

  Future<Map<String, dynamic>> getNotificationPreferences() {
    return _guard(() async {
      final res = await _dio.get('/dev-app/chat/notification-preferences');
      return _mapFrom(res.data);
    });
  }

  Future<Map<String, dynamic>> updateNotificationPreferences(
    Map<String, dynamic> body,
  ) {
    return _guard(() async {
      final res = await _dio.patch(
        '/dev-app/chat/notification-preferences',
        data: body,
      );
      return _mapFrom(res.data);
    });
  }

  Future<Map<String, dynamic>> setConversationMuted(
    int conversationId,
    bool muted,
  ) {
    return _guard(() async {
      final res = await _dio.patch(
        '/dev-app/chat/conversations/$conversationId/mute',
        data: {'muted': muted},
      );
      return _mapFrom(res.data);
    });
  }

  Future<Map<String, dynamic>> getAttachmentConfig() {
    return _guard(() async {
      final res = await _dio.get('/dev-app/chat/attachments/config');
      return _mapFrom(res.data);
    });
  }

  Future<Map<String, dynamic>> uploadAttachment(
    int conversationId, {
    required String filePath,
    required String fileName,
    CancelToken? cancelToken,
    void Function(int sent, int total)? onProgress,
  }) {
    return _guard(() async {
      final form = FormData.fromMap({
        'file': await MultipartFile.fromFile(filePath, filename: fileName),
      });
      final res = await _dio.post(
        '/dev-app/chat/conversations/$conversationId/attachments',
        data: form,
        cancelToken: cancelToken,
        onSendProgress: onProgress,
      );
      return _mapFrom(res.data);
    });
  }

  Future<Map<String, dynamic>> getAttachmentDownloadUrl(int attachmentId) {
    return _guard(() async {
      final res = await _dio.get('/dev-app/chat/attachments/$attachmentId/download');
      return _mapFrom(res.data);
    });
  }

  Future<String> downloadAttachmentToTemp(
    String signedUrl,
    String fileName, {
    CancelToken? cancelToken,
    void Function(int received, int total)? onProgress,
  }) async {
    final dir = await getTemporaryDirectory();
    final safe = fileName.replaceAll(RegExp(r'[^\w.\-() ]+'), '_');
    final targetPath = '${dir.path}${Platform.pathSeparator}$safe';
    await Dio().download(
      signedUrl,
      targetPath,
      cancelToken: cancelToken,
      onReceiveProgress: onProgress,
    );
    return targetPath;
  }

  Future<void> deleteAttachment(int attachmentId) {
    return _guard(() async {
      await _dio.delete('/dev-app/chat/attachments/$attachmentId');
    });
  }

  // ─── Local Cache & Offline Outbox ───

  Future<void> saveCachedConversations(List<Map<String, dynamic>> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('dev_chat_cached_convs', jsonEncode(items));
  }

  Future<List<Map<String, dynamic>>> loadCachedConversations() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('dev_chat_cached_convs');
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw);
    if (decoded is List) {
      return decoded.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    }
    return [];
  }

  Future<void> saveCachedMessages(
    int conversationId,
    List<Map<String, dynamic>> items,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('dev_chat_cached_msgs_$conversationId', jsonEncode(items));
  }

  Future<List<Map<String, dynamic>>> loadCachedMessages(int conversationId) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('dev_chat_cached_msgs_$conversationId');
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw);
    if (decoded is List) {
      return decoded.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    }
    return [];
  }

  Future<void> enqueuePendingMessage(
    int conversationId,
    Map<String, dynamic> pending,
  ) async {
    final list = await loadPendingMessages(conversationId);
    list.removeWhere((m) => m['clientMessageId'] == pending['clientMessageId']);
    list.add(pending);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('dev_chat_pending_$conversationId', jsonEncode(list));
  }

  Future<List<Map<String, dynamic>>> loadPendingMessages(int conversationId) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('dev_chat_pending_$conversationId');
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw);
    if (decoded is List) {
      return decoded.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    }
    return [];
  }

  Future<void> removePendingMessage(
    int conversationId,
    String clientMessageId,
  ) async {
    final list = await loadPendingMessages(conversationId);
    list.removeWhere((m) => m['clientMessageId'] == clientMessageId);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('dev_chat_pending_$conversationId', jsonEncode(list));
  }
}
