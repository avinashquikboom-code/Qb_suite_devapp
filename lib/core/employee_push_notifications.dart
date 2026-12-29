import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:go_router/go_router.dart';

import '../features/dev_chat/data/dev_chat_repository.dart';
import '../features/dev_chat/presentation/views/dev_chat_room_view.dart';
import '../features/dev_workspace/presentation/views/dev_issues_view.dart';
import '../features/workspace/data/production_api.dart';
import '../features/workspace/presentation/views/production_pages.dart';
import '../firebase_options.dart';

@pragma('vm:entry-point')
Future<void> productionFirebaseBackgroundHandler(RemoteMessage message) async {
  if (Firebase.apps.isEmpty) {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  }
}

class EmployeePushNotifications {
  EmployeePushNotifications._();
  static final instance = EmployeePushNotifications._();
  static final navigatorKey = GlobalKey<NavigatorState>();
  static const _channel = AndroidNotificationChannel(
    'quikboom_notifications',
    'QB Suite Notifications',
    description: 'Development tasks, projects, and work updates',
    importance: Importance.high,
  );

  final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();
  Dio? _dio;
  bool _initialized = false;
  StreamSubscription<String>? _tokenSubscription;
  // A notification tapped before the session/navigator was ready (e.g. cold start).
  int? _pendingWorkId;
  int? _pendingChatConversationId;
  int? _pendingIssueId;
  final _chatPushCtrl = StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get chatPushEvents => _chatPushCtrl.stream;

  Future<void> initialize() async {
    if (_initialized) return;
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );
      }
      await _local.initialize(
        const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(),
        ),
        onDidReceiveNotificationResponse: (response) =>
            _handleTap(_decodePayload(response.payload)),
      );
      await _local
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.createNotificationChannel(_channel);
      await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      FirebaseMessaging.onBackgroundMessage(
        productionFirebaseBackgroundHandler,
      );
      FirebaseMessaging.onMessage.listen(_showForeground);
      FirebaseMessaging.onMessageOpenedApp.listen(
        (message) => _handleTap(message.data),
      );
      _tokenSubscription = FirebaseMessaging.instance.onTokenRefresh.listen((
        token,
      ) {
        final dio = _dio;
        if (dio != null) unawaited(_register(dio, token));
      });
      final initial = await FirebaseMessaging.instance.getInitialMessage();
      if (initial != null) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _handleTap(initial.data),
        );
      }
      _initialized = true;
    } catch (error) {
      debugPrint('[FCM][Development] Initialization failed: $error');
    }
  }

  Future<void> register(Dio dio) async {
    _dio = dio;
    if (!_initialized) await initialize();
    try {
      final settings = await FirebaseMessaging.instance
          .getNotificationSettings();
      if (settings.authorizationStatus == AuthorizationStatus.denied) {
        await FirebaseMessaging.instance.requestPermission(
          alert: true,
          badge: true,
          sound: true,
        );
      }
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty) await _register(dio, token);
    } catch (error) {
      debugPrint('[FCM][Development] Token registration failed: $error');
    }
    final pending = _pendingWorkId;
    if (pending != null) {
      _pendingWorkId = null;
      unawaited(_openTask(pending));
    }
    final pendingChat = _pendingChatConversationId;
    if (pendingChat != null) {
      _pendingChatConversationId = null;
      unawaited(_openChatConversation(pendingChat));
    }
    final pendingIssue = _pendingIssueId;
    if (pendingIssue != null) {
      _pendingIssueId = null;
      unawaited(_openIssue(pendingIssue));
    }
  }

  Future<void> _register(Dio dio, String token) async {
    await dio.post(
      '/notifications/device-token',
      data: {
        'token': token,
        'platform': Platform.isIOS ? 'IOS' : 'ANDROID',
        'deviceType': 'DEV_APP',
      },
    );
  }

  Future<void> unregister(Dio dio) async {
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty) {
        await dio.delete('/notifications/device-token', data: {'token': token});
      }
    } catch (error) {
      debugPrint('[FCM][Development] Token unregister failed: $error');
    }
    _dio = null;
  }

  Future<void> dispose() async {
    await _tokenSubscription?.cancel();
    _tokenSubscription = null;
  }

  Future<void> _showForeground(RemoteMessage message) async {
    final title =
        message.notification?.title ??
        message.data['title']?.toString() ??
        'QB Suite';
    final body =
        message.notification?.body ?? message.data['body']?.toString() ?? '';
    if (body.isEmpty && title == 'QB Suite') return;

    final nType = '${message.data['notificationType'] ?? message.data['type'] ?? ''}';
    if (nType.startsWith('CHAT_') && !_chatPushCtrl.isClosed) {
      _chatPushCtrl.add(Map<String, dynamic>.from(message.data));
    }
    final playSound = message.data['soundEnabled'] != 'false';

    await _local.show(
      message.messageId?.hashCode ??
          DateTime.now().millisecondsSinceEpoch ~/ 1000,
      title,
      body,
      NotificationDetails(
        android: AndroidNotificationDetails(
          'quikboom_notifications',
          'QB Suite Notifications',
          channelDescription: 'Development tasks, projects, and team chat',
          importance: Importance.high,
          priority: Priority.high,
          playSound: playSound,
          icon: '@drawable/ic_notification',
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: playSound,
        ),
      ),
      payload: jsonEncode(message.data),
    );
  }

  Map<String, dynamic> _decodePayload(String? payload) {
    if (payload == null || payload.isEmpty) return const {};
    try {
      final decoded = jsonDecode(payload);
      return decoded is Map ? Map<String, dynamic>.from(decoded) : const {};
    } catch (_) {
      return const {};
    }
  }

  /// Task Approved opens that task in My Work; Chat notifications open the conversation.
  void _handleTap(Map<String, dynamic> data) {
    final convId = int.tryParse('${data['conversationId'] ?? ''}');
    final nType = '${data['notificationType'] ?? data['type'] ?? ''}';
    if (convId != null && (nType.startsWith('CHAT_') || nType == 'DEV_CHAT')) {
      unawaited(_openChatConversation(convId));
      return;
    }
    final issueId = int.tryParse('${data['issueId'] ?? ''}');
    if (issueId != null) {
      unawaited(_openIssue(issueId));
      return;
    }
    final workId = int.tryParse('${data['workId'] ?? ''}');
    if ('${data['type']}' == 'TASK_APPROVED' && workId != null) {
      unawaited(_openTask(workId));
      return;
    }
    _openAttendance();
  }

  Future<void> _openChatConversation(int conversationId) async {
    final dio = _dio;
    final navigator = navigatorKey.currentState;
    if (dio == null || navigator == null) {
      _pendingChatConversationId = conversationId;
      return;
    }
    try {
      final conv = await DevChatRepository(dio).getConversationDetails(conversationId);
      if (!navigator.mounted) return;
      navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => DevChatRoomView(
            conversationId: conversationId,
            initialTitle: (conv['title'] ?? 'Team Chat').toString(),
            initialType: (conv['type'] ?? 'DIRECT').toString(),
          ),
        ),
      );
    } catch (error) {
      debugPrint('[FCM][Development] Could not open chat $conversationId: $error');
    }
  }

  Future<void> _openIssue(int issueId) async {
    final navigator = navigatorKey.currentState;
    if (_dio == null || navigator == null) {
      _pendingIssueId = issueId;
      return;
    }
    navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => DevIssueDetailView(issueId: issueId),
      ),
    );
  }

  Future<void> _openTask(int workId) async {
    final dio = _dio;
    final navigator = navigatorKey.currentState;
    if (dio == null || navigator == null) {
      _pendingWorkId = workId; // opened once the employee session is registered
      return;
    }
    try {
      final works = await ProductionApi(dio).works();
      final task = works.firstWhere(
        (work) => '${work['id'] ?? work['activityId']}' == '$workId',
      );
      navigator.push(
        MaterialPageRoute<void>(builder: (_) => ProductionTaskPage(task: task)),
      );
    } catch (error) {
      debugPrint('[FCM][Development] Could not open task $workId: $error');
      if (navigator.mounted) {
        GoRouter.of(navigator.context).go('/notifications');
      }
    }
  }

  void _openAttendance() {
    final context = navigatorKey.currentContext;
    if (context != null) GoRouter.of(context).go('/');
  }
}
