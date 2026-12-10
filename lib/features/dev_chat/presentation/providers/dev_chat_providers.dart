import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import '../../../../core/config/environment.dart';
import '../../../../core/employee_push_notifications.dart';
import '../../../../core/logging/dev_logger.dart';
import '../../../../core/storage/session_store.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../data/dev_chat_repository.dart';

final devChatSocketProvider = Provider<DevChatSocketService>((ref) {
  ref.watch(authenticatedSessionVersionProvider);
  final store = ref.watch(sessionStoreProvider);
  final service = DevChatSocketService(store);
  service.connect();
  ref.onDispose(service.dispose);
  return service;
});

final devChatUnreadCountProvider = FutureProvider<int>((ref) async {
  ref.watch(authenticatedSessionVersionProvider);
  final repo = ref.watch(devChatRepositoryProvider);
  final socket = ref.watch(devChatSocketProvider);

  final sub1 = socket.conversationUpdated.listen((_) => ref.invalidateSelf());
  final sub2 = socket.messageNew.listen((_) => ref.invalidateSelf());
  final sub3 = socket.messageRead.listen((_) => ref.invalidateSelf());
  final sub4 = EmployeePushNotifications.instance.chatPushEvents.listen((_) => ref.invalidateSelf());
  ref.onDispose(() {
    sub1.cancel();
    sub2.cancel();
    sub3.cancel();
    sub4.cancel();
  });

  try {
    return await repo.getUnreadCount();
  } catch (_) {
    return 0;
  }
});

class DevChatSocketService {
  DevChatSocketService(this._store);
  final SessionStore _store;

  io.Socket? _socket;
  final _messageNewCtrl = StreamController<Map<String, dynamic>>.broadcast();
  final _messageEditedCtrl = StreamController<Map<String, dynamic>>.broadcast();
  final _messageDeletedCtrl = StreamController<Map<String, dynamic>>.broadcast();
  final _messageReactionCtrl = StreamController<Map<String, dynamic>>.broadcast();
  final _messageReadCtrl = StreamController<Map<String, dynamic>>.broadcast();
  final _typingCtrl = StreamController<Map<String, dynamic>>.broadcast();
  final _presenceCtrl = StreamController<Map<String, dynamic>>.broadcast();
  final _conversationUpdatedCtrl = StreamController<Map<String, dynamic>>.broadcast();
  final _connectionCtrl = StreamController<bool>.broadcast();

  bool isConnected = false;

  Stream<Map<String, dynamic>> get messageNew => _messageNewCtrl.stream;
  Stream<Map<String, dynamic>> get messageEdited => _messageEditedCtrl.stream;
  Stream<Map<String, dynamic>> get messageDeleted => _messageDeletedCtrl.stream;
  Stream<Map<String, dynamic>> get messageReaction => _messageReactionCtrl.stream;
  Stream<Map<String, dynamic>> get messageRead => _messageReadCtrl.stream;
  Stream<Map<String, dynamic>> get typingEvents => _typingCtrl.stream;
  Stream<Map<String, dynamic>> get presenceEvents => _presenceCtrl.stream;
  Stream<Map<String, dynamic>> get conversationUpdated => _conversationUpdatedCtrl.stream;
  Stream<bool> get connectionChanges => _connectionCtrl.stream;

  void connect() {
    final token = _store.current?.accessToken;
    if (token == null || token.isEmpty) return;

    final origin = Uri.parse(Environment.apiBaseUrl).origin;
    final socket = io.io(
      '$origin/ws/dev-chat',
      io.OptionBuilder()
          .setPath('/ws/dev-chat')
          .setTransports(['websocket'])
          .enableAutoConnect()
          .enableReconnection()
          .setAuth({'token': token})
          .build(),
    );

    socket.onConnect((_) {
      isConnected = true;
      DevLogger.socket('connected', detail: '$origin/ws/dev-chat');
      _connectionCtrl.add(true);
    });
    socket.onDisconnect((_) {
      isConnected = false;
      DevLogger.socket('disconnected');
      _connectionCtrl.add(false);
    });
    socket.onReconnect((_) {
      isConnected = true;
      DevLogger.socket('reconnected');
      _connectionCtrl.add(true);
    });

    socket.on('message:new', (d) => _emit(_messageNewCtrl, d));
    socket.on('message:edited', (d) => _emit(_messageEditedCtrl, d));
    socket.on('message:deleted', (d) => _emit(_messageDeletedCtrl, d));
    socket.on('message:reaction', (d) => _emit(_messageReactionCtrl, d));
    socket.on('message:read', (d) => _emit(_messageReadCtrl, d));
    socket.on('conversation:updated', (d) => _emit(_conversationUpdatedCtrl, d));
    socket.on('typing:start', (d) => _emit(_typingCtrl, {...?_asMap(d), 'typing': true}));
    socket.on('typing:stop', (d) => _emit(_typingCtrl, {...?_asMap(d), 'typing': false}));
    socket.on('user:online', (d) => _emit(_presenceCtrl, {...?_asMap(d), 'isOnline': true}));
    socket.on('user:offline', (d) => _emit(_presenceCtrl, {...?_asMap(d), 'isOnline': false}));

    _socket = socket;
  }

  Map<String, dynamic>? _asMap(dynamic data) {
    if (data is Map) return Map<String, dynamic>.from(data);
    return null;
  }

  void _emit(StreamController<Map<String, dynamic>> ctrl, dynamic data) {
    final m = _asMap(data);
    if (m != null && !ctrl.isClosed) ctrl.add(m);
  }

  void joinConversation(int conversationId) {
    _socket?.emit('conversation:join', {'conversationId': conversationId});
  }

  void sendTyping(int conversationId, bool isTyping) {
    _socket?.emit(isTyping ? 'typing:start' : 'typing:stop', {
      'conversationId': conversationId,
    });
  }

  void dispose() {
    _socket?.dispose();
    _messageNewCtrl.close();
    _messageEditedCtrl.close();
    _messageDeletedCtrl.close();
    _messageReactionCtrl.close();
    _messageReadCtrl.close();
    _typingCtrl.close();
    _presenceCtrl.close();
    _conversationUpdatedCtrl.close();
    _connectionCtrl.close();
  }
}
