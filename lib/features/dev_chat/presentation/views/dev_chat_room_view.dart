import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remixicon/remixicon.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../data/repositories/dev_repository.dart';
import '../../../workspace/presentation/providers/production_providers.dart';
import '../../data/dev_chat_repository.dart';
import '../providers/dev_chat_providers.dart';
import 'dev_project_group_info_view.dart';

class DevChatRoomView extends ConsumerStatefulWidget {
  const DevChatRoomView({
    super.key,
    required this.conversationId,
    required this.initialTitle,
    required this.initialType,
  });

  final int conversationId;
  final String initialTitle;
  final String initialType;

  @override
  ConsumerState<DevChatRoomView> createState() => _DevChatRoomViewState();
}

class _DevChatRoomViewState extends ConsumerState<DevChatRoomView> {
  final _msgCtrl = TextEditingController();
  final _searchCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  Map<String, dynamic>? _conversation;
  List<Map<String, dynamic>> _messages = [];
  List<Map<String, dynamic>> _pending = [];
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = false;
  int? _oldestId;
  bool _searchOpen = false;
  int _maxFileSizeMb = 25;
  final List<_StagedAttachment> _stagedAttachments = [];
  Map<String, dynamic>? _replyTo;
  Map<String, dynamic>? _editingMsg;
  String? _typingUser;
  Timer? _typingTimer;
  Timer? _typingSendTimer;
  bool _isTypingSent = false;

  final _subs = <StreamSubscription<dynamic>>[];

  int get _myEmployeeId {
    final p = ref.read(employeeProfileProvider).asData?.value;
    return int.tryParse('${p?['id'] ?? p?['employeeId'] ?? 0}') ?? 0;
  }

  @override
  void initState() {
    super.initState();
    _loadInitial();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final socket = ref.read(devChatSocketProvider);
      socket.joinConversation(widget.conversationId);

      _subs.add(socket.messageNew.listen((m) {
        if (m['conversationId'] != widget.conversationId || !mounted) return;
        setState(() {
          _pending.removeWhere((p) => p['clientMessageId'] == m['clientMessageId']);
          if (!_messages.any((x) => x['id'] == m['id'])) {
            _messages.add(m);
          }
        });
        if (m['senderId'] != _myEmployeeId) {
          ref.read(devChatRepositoryProvider).markConversationRead(widget.conversationId);
        }
        _scrollToBottom();
      }));

      _subs.add(socket.messageEdited.listen((m) {
        if (m['conversationId'] != widget.conversationId || !mounted) return;
        setState(() {
          final idx = _messages.indexWhere((x) => x['id'] == m['id']);
          if (idx >= 0) _messages[idx] = m;
        });
      }));

      _subs.add(socket.messageDeleted.listen((evt) {
        if (evt['conversationId'] != widget.conversationId || !mounted) return;
        setState(() {
          final idx = _messages.indexWhere((x) => x['id'] == evt['messageId']);
          if (idx >= 0) {
            _messages[idx] = {
              ..._messages[idx],
              'isDeleted': true,
              'content': 'This message was deleted',
            };
          }
        });
      }));

      _subs.add(socket.messageReaction.listen((evt) {
        if (evt['conversationId'] != widget.conversationId || !mounted) return;
        setState(() {
          final idx = _messages.indexWhere((x) => x['id'] == evt['messageId']);
          if (idx >= 0) {
            _messages[idx] = {..._messages[idx], 'reactions': evt['reactions'] ?? []};
          }
        });
      }));

      _subs.add(socket.messageRead.listen((evt) {
        if (evt['conversationId'] != widget.conversationId || !mounted) return;
        final readerId = evt['employeeId'];
        final readAt = evt['readAt'];
        setState(() {
          for (final m in _messages) {
            if (m['receipts'] is List) {
              for (final r in (m['receipts'] as List)) {
                if (r is Map && r['employeeId'] == readerId) {
                  r['readAt'] = readAt;
                }
              }
            }
          }
        });
      }));

      _subs.add(socket.typingEvents.listen((evt) {
        if (evt['conversationId'] != widget.conversationId || !mounted) return;
        if (evt['employeeId'] == _myEmployeeId) return;
        setState(() {
          _typingUser = evt['typing'] == true
              ? (evt['employeeName'] ?? 'Someone').toString()
              : null;
        });
        _typingTimer?.cancel();
        if (evt['typing'] == true) {
          _typingTimer = Timer(const Duration(seconds: 4), () {
            if (mounted) setState(() => _typingUser = null);
          });
        }
      }));

      _subs.add(socket.connectionChanges.listen((connected) {
        if (connected) {
          socket.joinConversation(widget.conversationId);
          _syncPendingOutbox();
        }
      }));
    });
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _typingTimer?.cancel();
    _typingSendTimer?.cancel();
    _msgCtrl.dispose();
    _searchCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadInitial() async {
    final repo = ref.read(devChatRepositoryProvider);
    _pending = await repo.loadPendingMessages(widget.conversationId);
    try {
      final results = await Future.wait([
        repo.getConversationDetails(widget.conversationId),
        repo.getMessages(
          widget.conversationId,
          search: _searchCtrl.text,
        ),
      ]);
      await repo.markConversationRead(widget.conversationId);
      ref.invalidate(devChatUnreadCountProvider);
      if (!mounted) return;
      setState(() {
        _conversation = results[0];
        final msgData = results[1];
        _messages = List<Map<String, dynamic>>.from(msgData['items'] as List);
        _hasMore = msgData['hasMore'] == true;
        _oldestId = int.tryParse('${msgData['oldestId']}');
        _loading = false;
      });
      _scrollToBottom();
      _syncPendingOutbox();
    } catch (_) {
      final cached = await repo.loadCachedMessages(widget.conversationId);
      if (!mounted) return;
      setState(() {
        _messages = cached;
        _loading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || !_hasMore || _oldestId == null) return;
    setState(() => _loadingMore = true);
    try {
      final res = await ref.read(devChatRepositoryProvider).getMessages(
            widget.conversationId,
            beforeId: _oldestId,
          );
      if (!mounted) return;
      final older = List<Map<String, dynamic>>.from(res['items'] as List);
      setState(() {
        _messages.insertAll(0, older);
        _hasMore = res['hasMore'] == true;
        _oldestId = int.tryParse('${res['oldestId']}');
        _loadingMore = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  Future<void> _syncPendingOutbox() async {
    final repo = ref.read(devChatRepositoryProvider);
    final pending = await repo.loadPendingMessages(widget.conversationId);
    for (final p in pending) {
      try {
        final sent = await repo.sendMessage(
          widget.conversationId,
          clientMessageId: p['clientMessageId'].toString(),
          content: p['content']?.toString(),
          replyToMessageId: int.tryParse('${p['replyToMessageId']}'),
          referenceType: p['referenceType']?.toString(),
          referenceId: int.tryParse('${p['referenceId']}'),
          attachments: (p['attachments'] as List?)
              ?.map((e) => Map<String, dynamic>.from(e as Map))
              .toList(),
        );
        await repo.removePendingMessage(
          widget.conversationId,
          p['clientMessageId'].toString(),
        );
        if (!mounted) return;
        setState(() {
          _pending.removeWhere((x) => x['clientMessageId'] == p['clientMessageId']);
          if (!_messages.any((x) => x['id'] == sent['id'])) {
            _messages.add(sent);
          }
        });
      } catch (_) {}
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _onTextChanged(String val) {
    final socket = ref.read(devChatSocketProvider);
    if (val.trim().isNotEmpty && !_isTypingSent) {
      _isTypingSent = true;
      socket.sendTyping(widget.conversationId, true);
    }
    _typingSendTimer?.cancel();
    _typingSendTimer = Timer(const Duration(seconds: 2), () {
      if (_isTypingSent) {
        _isTypingSent = false;
        socket.sendTyping(widget.conversationId, false);
      }
    });
  }

  Future<void> _sendTextOrEdit() async {
    final text = _msgCtrl.text.trim();
    final readyAttachments = _stagedAttachments
        .where((a) => a.uploadedMeta != null)
        .map((a) => a.uploadedMeta!)
        .toList();
    if (text.isEmpty && readyAttachments.isEmpty) return;

    final repo = ref.read(devChatRepositoryProvider);
    if (_editingMsg != null) {
      if (text.isEmpty) return;
      final msgId = int.tryParse('${_editingMsg!['id']}') ?? 0;
      _msgCtrl.clear();
      setState(() => _editingMsg = null);
      try {
        final updated = await repo.editMessage(msgId, text);
        if (!mounted) return;
        setState(() {
          final idx = _messages.indexWhere((x) => x['id'] == msgId);
          if (idx >= 0) _messages[idx] = updated;
        });
      } catch (err) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Edit failed: $err')),
        );
      }
      return;
    }

    final cid = '${_myEmployeeId}_${DateTime.now().microsecondsSinceEpoch}';
    final replyId = _replyTo != null ? int.tryParse('${_replyTo!['id']}') : null;
    final pendingItem = <String, dynamic>{
      'clientMessageId': cid,
      'senderId': _myEmployeeId,
      if (text.isNotEmpty) 'content': text,
      'replyToMessageId': replyId,
      'replyTo': _replyTo,
      if (readyAttachments.isNotEmpty) 'attachments': readyAttachments,
      'createdAt': DateTime.now().toIso8601String(),
      'isPending': true,
      'failed': false,
    };

    _msgCtrl.clear();
    if (_isTypingSent) {
      _isTypingSent = false;
      ref.read(devChatSocketProvider).sendTyping(widget.conversationId, false);
    }
    setState(() {
      _replyTo = null;
      _stagedAttachments.removeWhere((a) => a.uploadedMeta != null);
      _pending.add(pendingItem);
    });
    _scrollToBottom();
    await repo.enqueuePendingMessage(widget.conversationId, pendingItem);

    try {
      final sent = await repo.sendMessage(
        widget.conversationId,
        clientMessageId: cid,
        content: text.isNotEmpty ? text : null,
        replyToMessageId: replyId,
        attachments: readyAttachments.isNotEmpty ? readyAttachments : null,
      );
      await repo.removePendingMessage(widget.conversationId, cid);
      if (!mounted) return;
      setState(() {
        _pending.removeWhere((p) => p['clientMessageId'] == cid);
        if (!_messages.any((x) => x['id'] == sent['id'])) {
          _messages.add(sent);
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        final idx = _pending.indexWhere((p) => p['clientMessageId'] == cid);
        if (idx >= 0) _pending[idx]['failed'] = true;
      });
    }
  }

  Future<void> _openAttachmentMenu() async {
    try {
      final cfg = await ref.read(devChatRepositoryProvider).getAttachmentConfig();
      if (mounted && cfg['maxFileSizeMb'] != null) {
        _maxFileSizeMb = int.tryParse('${cfg['maxFileSizeMb']}') ?? 25;
      }
    } catch (_) {}

    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    'Share Files',
                    style: AppTypography.inter(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                  const Spacer(),
                  Text(
                    'Max $_maxFileSizeMb MB / file',
                    style: AppTypography.inter(fontSize: 11.5, color: AppColors.textSecondary),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  _attachMenuOption(ctx, Remix.image_line, 'Gallery', AppColors.primary, FileType.image, null),
                  _attachMenuOption(ctx, Remix.video_line, 'Photos & Videos', const Color(0xFF0284C7), FileType.media, null),
                  _attachMenuOption(ctx, Remix.file_text_line, 'Documents', const Color(0xFFD97706), FileType.custom, ['pdf', 'doc', 'docx', 'xls', 'xlsx', 'ppt', 'pptx', 'txt', 'csv', 'rtf']),
                  _attachMenuOption(ctx, Remix.music_2_line, 'Audio Files', const Color(0xFF7C3AED), FileType.audio, null),
                  _attachMenuOption(ctx, Remix.folder_zip_line, 'Browse All Files', const Color(0xFF475569), FileType.any, null),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _attachMenuOption(
    BuildContext ctx,
    IconData icon,
    String label,
    Color color,
    FileType type,
    List<String>? exts,
  ) {
    return InkWell(
      onTap: () {
        Navigator.pop(ctx);
        _pickMultipleAndStage(type, exts);
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 100,
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.2)),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              style: AppTypography.inter(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickMultipleAndStage(FileType type, List<String>? exts) async {
    final files = await FilePicker.pickFiles(
      type: type,
      allowedExtensions: exts,
    );
    if (files.isEmpty) return;

    for (final f in files) {
      if (f.path == null) continue;
      final size = File(f.path!).lengthSync();
      final staged = _StagedAttachment(
        id: '${DateTime.now().microsecondsSinceEpoch}_${f.name}',
        fileName: f.name,
        filePath: f.path!,
        fileSize: size,
      );
      setState(() => _stagedAttachments.add(staged));
      _uploadStagedFile(staged);
    }
  }

  Future<void> _uploadStagedFile(_StagedAttachment staged) async {
    final cancelToken = CancelToken();
    setState(() {
      staged.cancelToken = cancelToken;
      staged.error = null;
      staged.progress = 0;
    });
    try {
      final uploaded = await ref.read(devChatRepositoryProvider).uploadAttachment(
            widget.conversationId,
            filePath: staged.filePath,
            fileName: staged.fileName,
            cancelToken: cancelToken,
            onProgress: (sent, total) {
              if (!mounted || total <= 0) return;
              setState(() => staged.progress = sent / total);
            },
          );
      if (!mounted) return;
      setState(() {
        staged.progress = 1;
        staged.uploadedMeta = uploaded;
      });
    } catch (err) {
      if (!mounted) return;
      if (err is DioException && CancelToken.isCancel(err)) {
        setState(() => _stagedAttachments.remove(staged));
      } else {
        setState(() => staged.error = err.toString());
      }
    }
  }

  Future<void> _downloadAttachment(Map<String, dynamic> att) async {
    final attId = int.tryParse('${att['id']}') ?? 0;
    final name = (att['originalFileName'] ?? att['fileName'] ?? 'file').toString();
    try {
      String? signedUrl = att['signedUrl']?.toString();
      if (attId > 0) {
        final info = await ref.read(devChatRepositoryProvider).getAttachmentDownloadUrl(attId);
        signedUrl = info['signedUrl']?.toString() ?? signedUrl;
      }
      if (signedUrl == null || signedUrl.isEmpty) {
        throw Exception('Signed download URL unavailable');
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Downloading $name...')),
      );
      final savedPath = await ref.read(devChatRepositoryProvider).downloadAttachmentToTemp(signedUrl, name);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Saved to $savedPath')),
      );
    } catch (err) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Download failed: $err')),
      );
    }
  }

  void _previewImage(String url, String title) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
            title: Text(title, style: const TextStyle(fontSize: 15)),
          ),
          body: Center(
            child: InteractiveViewer(
              child: Image.network(url, fit: BoxFit.contain),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openShareRecordSheet() async {
    final devRepo = ref.read(devRepositoryProvider);
    String kind = 'TASK';
    List<Map<String, dynamic>> items = [];
    bool busy = true;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          Future<void> loadKind(String next) async {
            setModalState(() {
              kind = next;
              busy = true;
            });
            try {
              final list = switch (next) {
                'PROJECT' => await devRepo.fetchProjects(),
                'ISSUE' => await devRepo.fetchIssues(),
                _ => await devRepo.fetchTasks(),
              };
              if (ctx.mounted) {
                setModalState(() {
                  items = list;
                  busy = false;
                });
              }
            } catch (_) {
              if (ctx.mounted) setModalState(() => busy = false);
            }
          }

          if (busy && items.isEmpty) {
            loadKind(kind);
          }

          return SizedBox(
            height: MediaQuery.sizeOf(ctx).height * 0.65,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                  child: Row(
                    children: [
                      Text(
                        'Share QB Suite Record',
                        style: AppTypography.inter(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Remix.close_line),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      for (final k in ['TASK', 'PROJECT', 'ISSUE']) ...[
                        ChoiceChip(
                          label: Text(k),
                          selected: kind == k,
                          selectedColor: AppColors.primary,
                          labelStyle: TextStyle(
                            color: kind == k ? Colors.white : AppColors.textPrimary,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                          onSelected: (_) => loadKind(k),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
                const Divider(),
                Expanded(
                  child: busy
                      ? const Center(child: CircularProgressIndicator())
                      : items.isEmpty
                          ? const Center(child: Text('No records found.'))
                          : ListView.separated(
                              padding: const EdgeInsets.all(12),
                              itemCount: items.length,
                              separatorBuilder: (_, _) => const SizedBox(height: 6),
                              itemBuilder: (_, i) {
                                final item = items[i];
                                final title = (item['title'] ?? item['name'] ?? 'Record').toString();
                                final sub = '${item['code'] ?? '#${item['id']}'} · ${item['status'] ?? ''}';
                                return ListTile(
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    side: const BorderSide(color: AppColors.border),
                                  ),
                                  title: Text(
                                    title,
                                    style: AppTypography.inter(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  subtitle: Text(sub, style: const TextStyle(fontSize: 12)),
                                  trailing: const Icon(Remix.send_plane_fill, color: AppColors.primary, size: 18),
                                  onTap: () async {
                                    Navigator.pop(ctx);
                                    final cid = '${_myEmployeeId}_${DateTime.now().microsecondsSinceEpoch}';
                                    final sent = await ref.read(devChatRepositoryProvider).sendMessage(
                                      widget.conversationId,
                                      clientMessageId: cid,
                                      referenceType: kind,
                                      referenceId: int.tryParse('${item['id']}'),
                                    );
                                    if (mounted) {
                                      setState(() {
                                        if (!_messages.any((x) => x['id'] == sent['id'])) {
                                          _messages.add(sent);
                                        }
                                      });
                                      _scrollToBottom();
                                    }
                                  },
                                );
                              },
                            ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _openGroupInfo() async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => DevProjectGroupInfoView(groupId: widget.conversationId),
      ),
    );
    _loadInitial();
  }

  void _showMessageActions(Map<String, dynamic> msg) {
    final isMine = msg['senderId'] == _myEmployeeId;
    final isDeleted = msg['isDeleted'] == true;
    if (isDeleted) return;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: ['👍', '❤️', '🔥', '✅', '🚀'].map((emoji) {
                  return InkWell(
                    onTap: () async {
                      Navigator.pop(ctx);
                      await ref
                          .read(devChatRepositoryProvider)
                          .toggleReaction(int.parse('${msg['id']}'), emoji);
                    },
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(emoji, style: const TextStyle(fontSize: 20)),
                    ),
                  );
                }).toList(),
              ),
            ),
            ListTile(
              leading: const Icon(Remix.reply_line),
              title: const Text('Reply'),
              onTap: () {
                Navigator.pop(ctx);
                setState(() => _replyTo = msg);
              },
            ),
            if ((msg['content'] ?? '').toString().isNotEmpty)
              ListTile(
                leading: const Icon(Remix.file_copy_line),
                title: const Text('Copy Text'),
                onTap: () {
                  Clipboard.setData(ClipboardData(text: msg['content'].toString()));
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Copied to clipboard')),
                  );
                },
              ),
            if (isMine && (msg['content'] ?? '').toString().isNotEmpty)
              ListTile(
                leading: const Icon(Remix.edit_line),
                title: const Text('Edit Message'),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() {
                    _editingMsg = msg;
                    _msgCtrl.text = msg['content'].toString();
                  });
                },
              ),
            if (isMine)
              ListTile(
                leading: const Icon(Remix.delete_bin_line, color: Colors.red),
                title: const Text('Delete Message', style: TextStyle(color: Colors.red)),
                onTap: () async {
                  Navigator.pop(ctx);
                  await ref
                      .read(devChatRepositoryProvider)
                      .deleteMessage(int.parse('${msg['id']}'));
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _openSharedRecord(Map<String, dynamic> msg) async {
    final type = (msg['referenceType'] ?? '').toString();
    final id = int.tryParse('${msg['referenceId']}') ?? 0;
    if (id == 0) return;
    final devRepo = ref.read(devRepositoryProvider);
    try {
      final data = switch (type) {
        'PROJECT' => await devRepo.fetchProjectDetail(id),
        'ISSUE' => await devRepo.fetchIssueDetail(id),
        _ => await devRepo.fetchTaskDetail(id),
      };
      if (!mounted) return;
      showModalBottomSheet<void>(
        context: context,
        backgroundColor: Colors.white,
        builder: (_) => Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$type #$id',
                style: AppTypography.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                (data['title'] ?? data['name'] ?? 'Details').toString(),
                style: AppTypography.inter(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Text(
                'Status: ${data['status'] ?? '—'} · Priority: ${data['priority'] ?? '—'}',
                style: AppTypography.inter(fontSize: 13, color: AppColors.textSecondary),
              ),
              if ((data['description'] ?? '').toString().isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  data['description'].toString(),
                  maxLines: 5,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.inter(fontSize: 13),
                ),
              ],
            ],
          ),
        ),
      );
    } catch (err) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Access denied or unavailable: $err')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = (_conversation?['title'] ?? widget.initialTitle).toString();
    final isGroup = (_conversation?['type'] ?? widget.initialType) == 'PROJECT_GROUP';
    final isPeerOnline = !isGroup &&
        _conversation?['peer'] is Map &&
        _conversation!['peer']['isOnline'] == true;
    final onlineCount = _conversation?['onlineCount'] ?? 0;
    final totalCount = _conversation?['totalCount'] ?? (_conversation?['members'] as List?)?.length ?? 0;
    final subtitle = _typingUser != null
        ? '$_typingUser is typing...'
        : isGroup
            ? '$onlineCount online · $totalCount members'
            : (isPeerOnline ? 'Online' : 'Offline');

    final combined = [..._messages, ..._pending];

    return Scaffold(
      backgroundColor: const Color(0xFFF4F7F5),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0.5,
        titleSpacing: 0,
        title: InkWell(
          onTap: isGroup ? _openGroupInfo : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              Text(
                subtitle,
                style: AppTypography.inter(
                  fontSize: 11.5,
                  color: _typingUser != null || isPeerOnline
                      ? AppColors.primary
                      : AppColors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        actions: [
          IconButton(
            onPressed: () async {
              final members = (_conversation?['members'] as List? ?? []);
              final me = members.cast<Map?>().firstWhere(
                (m) => m?['employeeId'] == _myEmployeeId,
                orElse: () => null,
              );
              final currentlyMuted = me?['mutedNotifications'] == true;
              final nextMuted = !currentlyMuted;
              final messenger = ScaffoldMessenger.of(context);
              try {
                await ref
                    .read(devChatRepositoryProvider)
                    .setConversationMuted(widget.conversationId, nextMuted);
                if (me != null) me['mutedNotifications'] = nextMuted;
                if (mounted) {
                  setState(() {});
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text(
                        nextMuted
                            ? 'Conversation muted'
                            : 'Conversation unmuted',
                      ),
                    ),
                  );
                }
              } catch (_) {}
            },
            icon: Icon(
              ((_conversation?['members'] as List? ?? []).cast<Map?>().firstWhere(
                        (m) => m?['employeeId'] == _myEmployeeId,
                        orElse: () => null,
                      )?['mutedNotifications'] ==
                  true)
                  ? Remix.notification_off_line
                  : Remix.notification_3_line,
              size: 20,
            ),
            tooltip: 'Mute / Unmute Notifications',
          ),
          IconButton(
            onPressed: () => setState(() => _searchOpen = !_searchOpen),
            icon: const Icon(Remix.search_line, size: 20),
          ),
          if (isGroup)
            IconButton(
              onPressed: _openGroupInfo,
              icon: const Icon(Remix.information_line, size: 20),
            ),
        ],
      ),
      body: Column(
        children: [
          if (_searchOpen)
            Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
              child: TextField(
                controller: _searchCtrl,
                onSubmitted: (_) => _loadInitial(),
                decoration: InputDecoration(
                  hintText: 'Search in conversation...',
                  suffixIcon: IconButton(
                    icon: const Icon(Remix.close_line, size: 18),
                    onPressed: () {
                      _searchCtrl.clear();
                      setState(() => _searchOpen = false);
                      _loadInitial();
                    },
                  ),
                  isDense: true,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : ListView.builder(
                    controller: _scrollCtrl,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    itemCount: combined.length + (_hasMore ? 1 : 0),
                    itemBuilder: (context, idx) {
                      if (_hasMore && idx == 0) {
                        return Center(
                          child: TextButton(
                            onPressed: _loadMore,
                            child: Text(_loadingMore ? 'Loading...' : 'Load earlier messages'),
                          ),
                        );
                      }
                      final msgIdx = _hasMore ? idx - 1 : idx;
                      final msg = combined[msgIdx];
                      final prevMsg = msgIdx > 0 ? combined[msgIdx - 1] : null;
                      final showDate = _shouldShowDate(prevMsg, msg);

                      return Column(
                        children: [
                          if (showDate) _dateSeparator(msg['createdAt']),
                          _buildBubble(msg),
                        ],
                      );
                    },
                  ),
          ),
          if (_replyTo != null || _editingMsg != null)
            Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(14, 8, 8, 4),
              child: Row(
                children: [
                  Container(width: 3, height: 32, color: AppColors.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _editingMsg != null
                          ? 'Editing: ${_editingMsg!['content']}'
                          : 'Replying to: ${_replyTo!['content'] ?? 'Attachment'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.inter(fontSize: 12, color: AppColors.textSecondary),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Remix.close_line, size: 18),
                    onPressed: () => setState(() {
                      _replyTo = null;
                      _editingMsg = null;
                    }),
                  ),
                ],
              ),
            ),
          if (_stagedAttachments.isNotEmpty)
            Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
              height: 82,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _stagedAttachments.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final s = _stagedAttachments[i];
                  return Container(
                    width: 210,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: s.error != null ? Colors.red.shade300 : AppColors.border,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                s.fileName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.inter(fontSize: 11.5, fontWeight: FontWeight.w700),
                              ),
                            ),
                            InkWell(
                              onTap: () {
                                if (s.uploadedMeta == null && s.error == null) {
                                  s.cancelToken?.cancel();
                                }
                                setState(() => _stagedAttachments.removeAt(i));
                              },
                              child: const Icon(Remix.close_circle_fill, size: 16, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        if (s.error != null)
                          InkWell(
                            onTap: () => _uploadStagedFile(s),
                            child: Text(
                              'Failed · Tap to retry',
                              style: AppTypography.inter(fontSize: 10.5, color: Colors.red, fontWeight: FontWeight.w600),
                            ),
                          )
                        else if (s.uploadedMeta != null)
                          Text(
                            'Ready · ${_formatBytes(s.fileSize)}',
                            style: AppTypography.inter(fontSize: 10.5, color: AppColors.primary, fontWeight: FontWeight.w600),
                          )
                        else
                          LinearProgressIndicator(
                            value: s.progress > 0 ? s.progress : null,
                            minHeight: 4,
                            color: AppColors.primary,
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
          Container(
            color: Colors.white,
            padding: EdgeInsets.fromLTRB(
              8,
              8,
              8,
              8 + MediaQuery.paddingOf(context).bottom,
            ),
            child: Row(
              children: [
                IconButton(
                  onPressed: _openAttachmentMenu,
                  icon: const Icon(Remix.attachment_2, color: AppColors.textSecondary),
                  tooltip: 'Attach Files',
                ),
                IconButton(
                  onPressed: _openShareRecordSheet,
                  icon: const Icon(Remix.share_forward_box_line, color: AppColors.primary),
                  tooltip: 'Share Project, Task or Issue',
                ),
                Expanded(
                  child: TextField(
                    controller: _msgCtrl,
                    onChanged: _onTextChanged,
                    minLines: 1,
                    maxLines: 4,
                    decoration: InputDecoration(
                      hintText: 'Type a message...',
                      filled: true,
                      fillColor: const Color(0xFFF1F5F9),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(22),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                CircleAvatar(
                  backgroundColor: AppColors.primary,
                  child: IconButton(
                    onPressed: _sendTextOrEdit,
                    icon: const Icon(Remix.send_plane_2_fill, color: Colors.white, size: 18),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  bool _shouldShowDate(Map<String, dynamic>? prev, Map<String, dynamic> curr) {
    if (prev == null) return true;
    final d1 = DateTime.tryParse('${prev['createdAt']}')?.toLocal();
    final d2 = DateTime.tryParse('${curr['createdAt']}')?.toLocal();
    if (d1 == null || d2 == null) return false;
    return d1.year != d2.year || d1.month != d2.month || d1.day != d2.day;
  }

  Widget _dateSeparator(dynamic raw) {
    final dt = DateTime.tryParse('$raw')?.toLocal();
    final label = dt == null ? '' : DateFormat('d MMM yyyy').format(dt);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Text(
          label,
          style: AppTypography.inter(fontSize: 11, color: AppColors.textSecondary, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  Widget _buildBubble(Map<String, dynamic> msg) {
    final isMine = msg['senderId'] == _myEmployeeId;
    final isPending = msg['isPending'] == true;
    final failed = msg['failed'] == true;
    final isDeleted = msg['isDeleted'] == true;
    final senderName = msg['sender'] is Map ? (msg['sender']['fullName'] ?? '') : '';
    final dt = DateTime.tryParse('${msg['createdAt']}')?.toLocal();
    final timeStr = dt != null ? DateFormat('hh:mm a').format(dt) : '';
    final receipts = (msg['receipts'] as List? ?? []);
    final isRead = receipts.any((r) => r is Map && r['readAt'] != null);
    final isDelivered = receipts.any((r) => r is Map && r['deliveredAt'] != null);

    final refMeta = msg['referenceMeta'] is Map ? Map<String, dynamic>.from(msg['referenceMeta'] as Map) : null;
    final attachments = (msg['attachments'] as List? ?? []);
    final reactions = (msg['reactions'] as List? ?? []);

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: () => _showMessageActions(msg),
        onTap: failed ? _syncPendingOutbox : null,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.78),
          decoration: BoxDecoration(
            color: isMine ? AppColors.primary : Colors.white,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(14),
              topRight: const Radius.circular(14),
              bottomLeft: Radius.circular(isMine ? 14 : 4),
              bottomRight: Radius.circular(isMine ? 4 : 14),
            ),
            border: isMine ? null : Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!isMine && senderName.toString().isNotEmpty && widget.initialType == 'PROJECT_GROUP')
                Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Text(
                    senderName.toString(),
                    style: AppTypography.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              if (msg['replyTo'] is Map)
                Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: isMine ? Colors.white.withValues(alpha: 0.16) : const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    (msg['replyTo']['content'] ?? 'Quoted message').toString(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.inter(
                      fontSize: 11.5,
                      color: isMine ? Colors.white70 : AppColors.textSecondary,
                    ),
                  ),
                ),
              if (refMeta != null)
                InkWell(
                  onTap: () => _openSharedRecord(msg),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: isMine ? Colors.white : const Color(0xFFF0FDF4),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${msg['referenceType']} · ${refMeta['code'] ?? refMeta['issueKey'] ?? '#${refMeta['id']}'}',
                          style: AppTypography.inter(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          (refMeta['title'] ?? '').toString(),
                          style: AppTypography.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          '${refMeta['status'] ?? ''} · ${refMeta['priority'] ?? ''}',
                          style: AppTypography.inter(fontSize: 11, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ),
              for (final a in attachments)
                _buildAttachmentCard(
                  Map<String, dynamic>.from(a as Map),
                  isMine: isMine,
                ),
              if ((msg['content'] ?? '').toString().isNotEmpty)
                Text(
                  msg['content'].toString(),
                  style: AppTypography.inter(
                    fontSize: 13.5,
                    fontStyle: isDeleted ? FontStyle.italic : FontStyle.normal,
                    color: isMine ? Colors.white : AppColors.textPrimary,
                  ),
                ),
              if (reactions.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Wrap(
                    spacing: 4,
                    children: reactions.map<Widget>((r) {
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Text('${r['reaction']}', style: const TextStyle(fontSize: 11)),
                      );
                    }).toList(),
                  ),
                ),
              const SizedBox(height: 3),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (msg['editedAt'] != null && !isDeleted)
                    Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: Text(
                        'edited',
                        style: AppTypography.inter(
                          fontSize: 10,
                          color: isMine ? Colors.white70 : AppColors.textSecondary,
                        ),
                      ),
                    ),
                  Text(
                    failed ? 'Tap to retry' : (isPending ? 'Sending...' : timeStr),
                    style: AppTypography.inter(
                      fontSize: 10,
                      color: failed
                          ? const Color(0xFFFEE2E2)
                          : (isMine ? Colors.white70 : AppColors.textSecondary),
                    ),
                  ),
                  if (isMine && !isPending && !isDeleted) ...[
                    const SizedBox(width: 4),
                    Icon(
                      isRead || isDelivered ? Remix.check_double_line : Remix.check_line,
                      size: 13,
                      color: isRead ? const Color(0xFFBBF7D0) : Colors.white70,
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAttachmentCard(
    Map<String, dynamic> att, {
    required bool isMine,
  }) {
    final name = (att['originalFileName'] ?? att['fileName'] ?? 'Attachment').toString();
    final ext = (att['fileExtension'] ?? (name.contains('.') ? name.split('.').last : '')).toString().toUpperCase();
    final type = (att['attachmentType'] ?? '').toString().toUpperCase();
    final mime = (att['fileType'] ?? '').toString().toLowerCase();
    final size = int.tryParse('${att['fileSize'] ?? 0}') ?? 0;
    final signedUrl = att['signedUrl']?.toString();
    final isImage = (type == 'IMAGE' || mime.startsWith('image/')) && ext != 'SVG';

    final icon = switch (type) {
      'IMAGE' => Remix.image_line,
      'VIDEO' => Remix.video_line,
      'AUDIO' => Remix.music_2_line,
      'PDF' => Remix.file_pdf_2_line,
      'ARCHIVE' => Remix.file_zip_line,
      'CODE' => Remix.code_s_slash_line,
      _ => Remix.file_text_line,
    };

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: isMine ? Colors.white.withValues(alpha: 0.15) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isMine ? Colors.white24 : AppColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isImage && signedUrl != null && signedUrl.isNotEmpty)
            InkWell(
              onTap: () => _previewImage(signedUrl, name),
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(9)),
                child: Image.network(
                  signedUrl,
                  height: 150,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox(
                    height: 80,
                    child: Center(child: Icon(Remix.image_line, size: 28)),
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              children: [
                Icon(icon, size: 20, color: isMine ? Colors.white : AppColors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: isMine ? Colors.white : AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        '${ext.isNotEmpty ? '$ext · ' : ''}${_formatBytes(size)}',
                        style: AppTypography.inter(
                          fontSize: 10.5,
                          color: isMine ? Colors.white70 : AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => _downloadAttachment(att),
                  icon: Icon(
                    Remix.download_2_line,
                    size: 18,
                    color: isMine ? Colors.white : AppColors.primary,
                  ),
                  tooltip: 'Download',
                  constraints: const BoxConstraints(),
                  padding: const EdgeInsets.all(4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

class _StagedAttachment {
  _StagedAttachment({
    required this.id,
    required this.fileName,
    required this.filePath,
    required this.fileSize,
  });

  final String id;
  final String fileName;
  final String filePath;
  final int fileSize;
  double progress = 0;
  CancelToken? cancelToken;
  Map<String, dynamic>? uploadedMeta;
  String? error;
}
