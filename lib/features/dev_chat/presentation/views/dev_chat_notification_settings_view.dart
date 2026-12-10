import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remixicon/remixicon.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../data/dev_chat_repository.dart';

class DevChatNotificationSettingsView extends ConsumerStatefulWidget {
  const DevChatNotificationSettingsView({super.key});

  @override
  ConsumerState<DevChatNotificationSettingsView> createState() =>
      _DevChatNotificationSettingsViewState();
}

class _DevChatNotificationSettingsViewState
    extends ConsumerState<DevChatNotificationSettingsView> {
  bool _loading = true;
  bool _saving = false;
  AuthorizationStatus? _osStatus;

  bool _directMessages = true;
  bool _projectGroups = true;
  bool _mentions = true;
  bool _attachments = true;
  bool _soundEnabled = true;
  bool _showMessagePreview = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final settings = await FirebaseMessaging.instance.getNotificationSettings();
      _osStatus = settings.authorizationStatus;
    } catch (_) {}

    try {
      final prefs =
          await ref.read(devChatRepositoryProvider).getNotificationPreferences();
      if (!mounted) return;
      setState(() {
        _directMessages = prefs['directMessages'] != false;
        _projectGroups = prefs['projectGroups'] != false;
        _mentions = prefs['mentions'] != false;
        _attachments = prefs['attachments'] != false;
        _soundEnabled = prefs['soundEnabled'] != false;
        _showMessagePreview = prefs['showMessagePreview'] != false;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _updatePref(String key, bool value) async {
    setState(() {
      _saving = true;
      switch (key) {
        case 'directMessages':
          _directMessages = value;
        case 'projectGroups':
          _projectGroups = value;
        case 'mentions':
          _mentions = value;
        case 'attachments':
          _attachments = value;
        case 'soundEnabled':
          _soundEnabled = value;
        case 'showMessagePreview':
          _showMessagePreview = value;
      }
    });
    try {
      await ref
          .read(devChatRepositoryProvider)
          .updateNotificationPreferences({key: value});
    } catch (err) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save preference: $err')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final permissionDenied = _osStatus == AuthorizationStatus.denied;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0.5,
        title: Text(
          'Notification Settings',
          style: AppTypography.inter(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (permissionDenied)
                  Container(
                    margin: const EdgeInsets.only(bottom: 14),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.red.shade200),
                    ),
                    child: Row(
                      children: [
                        const Icon(Remix.notification_off_line, color: Colors.red),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Device notifications are disabled in system settings. Enable them to receive push alerts.',
                            style: AppTypography.inter(fontSize: 12, color: Colors.red.shade900),
                          ),
                        ),
                      ],
                    ),
                  ),
                _sectionTitle('Chat Alerts'),
                _prefCard([
                  _switchTile(
                    'Direct Messages',
                    'Notify when a teammate sends a 1-on-1 message',
                    _directMessages,
                    (v) => _updatePref('directMessages', v),
                  ),
                  _switchTile(
                    'Project Group Chats',
                    'Notify for messages in assigned project groups',
                    _projectGroups,
                    (v) => _updatePref('projectGroups', v),
                  ),
                  _switchTile(
                    'Mentions (@name)',
                    'Notify when someone mentions you in chat',
                    _mentions,
                    (v) => _updatePref('mentions', v),
                  ),
                  _switchTile(
                    'Files & Attachments',
                    'Notify when images, videos, or documents are shared',
                    _attachments,
                    (v) => _updatePref('attachments', v),
                  ),
                ]),
                const SizedBox(height: 18),
                _sectionTitle('Sound & Privacy'),
                _prefCard([
                  _switchTile(
                    'Notification Sound',
                    'Play alert sound for incoming chat notifications',
                    _soundEnabled,
                    (v) => _updatePref('soundEnabled', v),
                  ),
                  _switchTile(
                    'Show Message Preview',
                    'Display message text inside push notifications',
                    _showMessagePreview,
                    (v) => _updatePref('showMessagePreview', v),
                  ),
                ]),
                if (_saving)
                  const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: Center(child: Text('Saving...', style: TextStyle(fontSize: 12))),
                  ),
              ],
            ),
    );
  }

  Widget _sectionTitle(String text) => Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 8),
        child: Text(
          text.toUpperCase(),
          style: AppTypography.inter(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.8,
            color: AppColors.textSecondary,
          ),
        ),
      );

  Widget _prefCard(List<Widget> children) => Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(children: children),
      );

  Widget _switchTile(
    String title,
    String subtitle,
    bool value,
    ValueChanged<bool> onChanged,
  ) {
    return SwitchListTile.adaptive(
      value: value,
      activeTrackColor: AppColors.primary,
      onChanged: onChanged,
      title: Text(
        title,
        style: AppTypography.inter(fontSize: 14, fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        subtitle,
        style: AppTypography.inter(fontSize: 12, color: AppColors.textSecondary),
      ),
    );
  }
}
