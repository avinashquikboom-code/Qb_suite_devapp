import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remixicon/remixicon.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/logging/dev_logger.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../data/dev_chat_repository.dart';
import '../providers/dev_chat_providers.dart';
import 'dev_chat_room_view.dart';
import 'dev_create_project_group_view.dart';

enum _ChatFilter { all, unread, direct, groups }

class DevChatListView extends ConsumerStatefulWidget {
  const DevChatListView({super.key});

  @override
  ConsumerState<DevChatListView> createState() => _DevChatListViewState();
}

class _DevChatListViewState extends ConsumerState<DevChatListView> {
  final _searchCtrl = TextEditingController();
  Timer? _debounce;
  _ChatFilter _filter = _ChatFilter.all;
  bool _loading = true;
  AppFailure? _failure;
  bool _showingCached = false;
  List<Map<String, dynamic>> _conversations = [];
  List<Map<String, dynamic>> _teamMembers = [];

  StreamSubscription<Map<String, dynamic>>? _convSub;
  StreamSubscription<Map<String, dynamic>>? _presSub;
  StreamSubscription<Map<String, dynamic>>? _msgSub;

  @override
  void initState() {
    super.initState();
    _loadData();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final socket = ref.read(devChatSocketProvider);
      _convSub = socket.conversationUpdated.listen((_) => _refreshQuietly());
      _msgSub = socket.messageNew.listen((_) => _refreshQuietly());
      _presSub = socket.presenceEvents.listen((evt) {
        final empId = int.tryParse('${evt['employeeId']}') ?? 0;
        final isOnline = evt['isOnline'] == true;
        if (empId == 0 || !mounted) return;
        setState(() {
          for (final c in _conversations) {
            if (c['peer'] is Map && c['peer']['id'] == empId) {
              c['peer']['isOnline'] = isOnline;
            }
          }
          for (final m in _teamMembers) {
            if (m['id'] == empId) m['isOnline'] = isOnline;
          }
        });
      });
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _convSub?.cancel();
    _presSub?.cancel();
    _msgSub?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onSearchChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) _loadData();
    });
  }

  Future<void> _refreshQuietly() async {
    try {
      final repo = ref.read(devChatRepositoryProvider);
      final convs = await repo.getConversations(
        search: _searchCtrl.text,
        unreadOnly: _filter == _ChatFilter.unread,
      );
      if (mounted) setState(() => _conversations = convs);
      ref.invalidate(devChatUnreadCountProvider);
    } catch (_) {}
  }

  Future<void> _loadData() async {
    setState(() {
      _loading = true;
      _failure = null;
      _showingCached = false;
    });

    final repo = ref.read(devChatRepositoryProvider);
    try {
      final results = await Future.wait([
        repo.getConversations(
          search: _searchCtrl.text,
          unreadOnly: _filter == _ChatFilter.unread,
        ),
        repo.getTeamMembers(search: _searchCtrl.text),
      ]);
      if (!mounted) return;
      setState(() {
        _conversations = results[0];
        _teamMembers = results[1];
        _loading = false;
      });
    } on AppFailure catch (err) {
      if (err.statusCode == 404) {
        DevLogger.error(
          'CHAT',
          'Route/configuration error (404) loading Internal Team Chat',
          error: err.message,
        );
      } else {
        DevLogger.warn('CHAT', 'Failed to load Internal Team Chat', error: err.message);
      }

      if (err.statusCode == null) {
        final cached = await repo.loadCachedConversations();
        if (cached.isNotEmpty && mounted) {
          setState(() {
            _conversations = cached;
            _showingCached = true;
            _loading = false;
          });
          return;
        }
      }

      if (!mounted) return;
      setState(() {
        _failure = err;
        _loading = false;
      });
    } catch (err) {
      DevLogger.error('CHAT', 'Unexpected error loading chat', error: err);
      if (!mounted) return;
      setState(() {
        _failure = AppFailure(err.toString());
        _loading = false;
      });
    }
  }

  Future<void> _openConversation(Map<String, dynamic> conv) async {
    final id = int.tryParse('${conv['id']}') ?? 0;
    if (id == 0) return;
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => DevChatRoomView(
          conversationId: id,
          initialTitle: (conv['title'] ?? 'Chat').toString(),
          initialType: (conv['type'] ?? 'DIRECT').toString(),
        ),
      ),
    );
    _refreshQuietly();
  }

  Future<void> _startDirectChat(Map<String, dynamic> emp) async {
    final targetId = int.tryParse('${emp['id']}') ?? 0;
    if (targetId == 0) return;
    try {
      final conv = await ref
          .read(devChatRepositoryProvider)
          .createDirectConversation(targetId);
      if (!mounted) return;
      await _openConversation(conv);
    } catch (err) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not start chat: $err')),
      );
    }
  }

  void _openTeamMemberPicker() {
    final pickerSearch = TextEditingController();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final q = pickerSearch.text.trim().toLowerCase();
          final filtered = _teamMembers.where((m) {
            if (q.isEmpty) return true;
            final name = (m['fullName'] ?? '${m['firstName']} ${m['lastName']}').toString().toLowerCase();
            final code = (m['employeeCode'] ?? '').toString().toLowerCase();
            final desig = (m['designation'] is Map ? m['designation']['name'] : '').toString().toLowerCase();
            return name.contains(q) || code.contains(q) || desig.contains(q);
          }).toList();

          return SizedBox(
            height: MediaQuery.sizeOf(ctx).height * 0.72,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 12, 8),
                  child: Row(
                    children: [
                      Text(
                        'Find Team Members',
                        style: AppTypography.inter(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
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
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: TextField(
                    controller: pickerSearch,
                    onChanged: (_) => setModalState(() {}),
                    decoration: InputDecoration(
                      hintText: 'Search Development teammates...',
                      prefixIcon: const Icon(Remix.search_line, size: 18),
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      isDense: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: AppColors.border),
                      ),
                    ),
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: filtered.isEmpty
                      ? Center(
                          child: Text(
                            'No Development team members found.',
                            style: AppTypography.inter(
                              fontSize: 13.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.all(12),
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (_, i) {
                            final emp = filtered[i];
                            final name = (emp['fullName'] ?? '${emp['firstName']} ${emp['lastName']}').toString();
                            final desig = (emp['designation'] is Map ? emp['designation']['name'] : null) ?? 'Developer';
                            final isOnline = emp['isOnline'] == true;
                            return ListTile(
                              onTap: () {
                                Navigator.pop(ctx);
                                _startDirectChat(emp);
                              },
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                                side: const BorderSide(color: AppColors.border),
                              ),
                              leading: Stack(
                                children: [
                                  CircleAvatar(
                                    backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                                    child: Text(
                                      _initials(name),
                                      style: AppTypography.inter(
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    right: 0,
                                    bottom: 0,
                                    child: Container(
                                      width: 10,
                                      height: 10,
                                      decoration: BoxDecoration(
                                        color: isOnline ? const Color(0xFF16A34A) : const Color(0xFF94A3B8),
                                        shape: BoxShape.circle,
                                        border: Border.all(color: Colors.white, width: 1.5),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              title: Text(
                                name,
                                style: AppTypography.inter(fontSize: 14, fontWeight: FontWeight.w700),
                              ),
                              subtitle: Text(
                                '$desig · ${isOnline ? 'Online' : 'Offline'}',
                                style: AppTypography.inter(fontSize: 12, color: AppColors.textSecondary),
                              ),
                              trailing: const Icon(Remix.chat_new_line, color: AppColors.primary, size: 20),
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

  @override
  Widget build(BuildContext context) {
    final totalUnread = _conversations.fold<int>(
      0,
      (sum, c) => sum + (int.tryParse('${c['unreadCount'] ?? 0}') ?? 0),
    );

    final filteredConvs = switch (_filter) {
      _ChatFilter.unread => _conversations.where((c) => (int.tryParse('${c['unreadCount'] ?? 0}') ?? 0) > 0).toList(),
      _ChatFilter.direct => _conversations.where((c) => c['type'] == 'DIRECT').toList(),
      _ChatFilter.groups => _conversations.where((c) => c['type'] == 'PROJECT_GROUP').toList(),
      _ChatFilter.all => _conversations,
    };

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Remix.arrow_left_s_line, color: AppColors.textPrimary),
        ),
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'Internal Team Chat',
                  style: AppTypography.inter(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                if (totalUnread > 0) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      totalUnread > 99 ? '99+' : '$totalUnread',
                      style: AppTypography.inter(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            Text(
              'Development Workspace',
              style: AppTypography.inter(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => const DevCreateProjectGroupView(),
                ),
              );
              _refreshQuietly();
            },
            icon: const Icon(Remix.group_line, color: AppColors.primary),
            tooltip: 'Create Project Group',
          ),
          IconButton(
            onPressed: _openTeamMemberPicker,
            icon: const Icon(Remix.chat_new_line, color: AppColors.primary),
            tooltip: 'New Conversation',
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'dev_chat_new_conv_fab',
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed: _openTeamMemberPicker,
        icon: const Icon(Remix.user_add_line, color: Colors.white, size: 18),
        label: Text(
          'New Chat',
          style: AppTypography.inter(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Column(
              children: [
                TextField(
                  controller: _searchCtrl,
                  onChanged: _onSearchChanged,
                  decoration: InputDecoration(
                    hintText: 'Search developers, chats or projects...',
                    hintStyle: AppTypography.inter(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                    prefixIcon: const Icon(
                      Remix.search_line,
                      size: 18,
                      color: AppColors.textSecondary,
                    ),
                    suffixIcon: _searchCtrl.text.isNotEmpty
                        ? IconButton(
                            onPressed: () {
                              _searchCtrl.clear();
                              _loadData();
                            },
                            icon: const Icon(Remix.close_line, size: 18),
                          )
                        : null,
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _filterChip(_ChatFilter.all, 'All'),
                      const SizedBox(width: 8),
                      _filterChip(_ChatFilter.unread, 'Unread'),
                      const SizedBox(width: 8),
                      _filterChip(_ChatFilter.direct, 'Direct Messages'),
                      const SizedBox(width: 8),
                      _filterChip(_ChatFilter.groups, 'Project Groups'),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (_showingCached)
            Container(
              width: double.infinity,
              color: const Color(0xFFFEF3C7),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Text(
                'Offline mode — showing cached conversations.',
                style: AppTypography.inter(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF92400E),
                ),
              ),
            ),
          const Divider(height: 1, color: AppColors.border),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _failure != null
                    ? _buildErrorState(_failure!)
                    : RefreshIndicator(
                        onRefresh: _loadData,
                        color: AppColors.primary,
                        child: _buildConversationList(filteredConvs),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _filterChip(_ChatFilter target, String label) {
    final active = _filter == target;
    return GestureDetector(
      onTap: () {
        setState(() => _filter = target);
        if (target == _ChatFilter.unread || _filter == _ChatFilter.unread) {
          _loadData();
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: active ? AppColors.primary : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: AppTypography.inter(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: active ? Colors.white : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildErrorState(AppFailure failure) {
    final code = failure.statusCode;
    final (title, subtitle, icon) = switch (code) {
      403 => (
          'Access Restricted',
          'Internal Team Chat is restricted to active Development Department employees.',
          Remix.lock_2_line,
        ),
      404 => (
          'Chat Service Unavailable',
          'The chat API endpoint could not be reached on the configured server. Please check backend deployment or try again.',
          Remix.route_line,
        ),
      401 => (
          'Session Expired',
          failure.message,
          Remix.shield_user_line,
        ),
      _ when code != null && code >= 500 => (
          'Server Error ($code)',
          failure.message,
          Remix.server_line,
        ),
      _ => (
          'Connection Issue',
          failure.message,
          Remix.wifi_off_line,
        ),
    };

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 32, color: const Color(0xFFDC2626)),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              style: AppTypography.inter(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: AppTypography.inter(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _loadData,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Remix.refresh_line, size: 18, color: Colors.white),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildConversationList(List<Map<String, dynamic>> items) {
    if (items.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 64),
          Center(
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(Remix.chat_3_line, size: 40, color: AppColors.primary),
            ),
          ),
          const SizedBox(height: 16),
          Center(
            child: Text(
              'No conversations yet',
              style: AppTypography.inter(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Center(
            child: Text(
              'Start a conversation with your Development team.',
              textAlign: TextAlign.center,
              style: AppTypography.inter(
                fontSize: 13.5,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          const SizedBox(height: 18),
          Center(
            child: FilledButton.icon(
              onPressed: _openTeamMemberPicker,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Remix.team_line, size: 18, color: Colors.white),
              label: const Text('Find Team Members'),
            ),
          ),
        ],
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 88),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, i) {
        final c = items[i];
        final isGroup = c['type'] == 'PROJECT_GROUP';
        final title = (c['title'] ?? 'Chat').toString();
        final lastText = (c['lastMessageText'] ?? 'No messages yet').toString();
        final unread = int.tryParse('${c['unreadCount'] ?? 0}') ?? 0;
        final isMuted = c['mutedNotifications'] == true;
        final isOnline = !isGroup && c['peer'] is Map && c['peer']['isOnline'] == true;
        final memberCount = int.tryParse('${c['memberCount'] ?? 0}') ?? 0;
        final ts = DateTime.tryParse('${c['lastMessageAt'] ?? ''}');
        final timeLabel = ts != null ? DateFormat('hh:mm a').format(ts.toLocal()) : '';

        return InkWell(
          onTap: () => _openConversation(c),
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: unread > 0 ? AppColors.primary.withValues(alpha: 0.35) : AppColors.border,
              ),
            ),
            child: Row(
              children: [
                Stack(
                  children: [
                    CircleAvatar(
                      radius: 23,
                      backgroundColor: isGroup
                          ? const Color(0xFFE0F2FE)
                          : AppColors.primary.withValues(alpha: 0.12),
                      child: isGroup
                          ? const Icon(Remix.group_line, color: Color(0xFF0284C7), size: 22)
                          : Text(
                              _initials(title),
                              style: AppTypography.inter(
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                            ),
                    ),
                    if (!isGroup)
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            color: isOnline ? const Color(0xFF16A34A) : const Color(0xFF94A3B8),
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              isGroup && memberCount > 0 ? '$title · $memberCount' : title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.inter(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                          if (isMuted)
                            const Padding(
                              padding: EdgeInsets.only(right: 4),
                              child: Icon(
                                Remix.volume_mute_line,
                                size: 14,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          if (timeLabel.isNotEmpty)
                            Text(
                              timeLabel,
                              style: AppTypography.inter(
                                fontSize: 11,
                                color: unread > 0 ? AppColors.primary : AppColors.textSecondary,
                                fontWeight: unread > 0 ? FontWeight.w700 : FontWeight.w500,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              lastText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.inter(
                                fontSize: 12.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                          if (unread > 0)
                            Container(
                              margin: const EdgeInsets.only(left: 8),
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.primary,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                unread > 99 ? '99+' : '$unread',
                                style: AppTypography.inter(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return 'D';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }
}
