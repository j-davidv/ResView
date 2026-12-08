import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../alerts/push_preferences.dart';
import '../alerts/alert_inbox.dart';
import '../domain/models.dart';
import '../storage/private_store.dart';
import '../storage/list_store.dart';
import '../storage/bookmark_library.dart';
import '../storage/history_library.dart';
import 'design.dart';
import 'appearance.dart';
import 'shared.dart';
import 'shell.dart';
import 'motion.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    required this.store,
    required this.lists,
    this.bookmarks,
    this.history,
    this.alerts,
    required this.push,
    required this.selection,
    required this.onChange,
    required this.onLocalDeleted,
    this.examTitle,
    this.examDetails,
    this.restoringPush = false,
    this.pushAlertsKey,
    super.key,
  });
  final PrivateStore store;
  final ListStore lists;
  final BookmarkLibrary? bookmarks;
  final HistoryLibrary? history;
  final AlertInbox? alerts;
  final PushPreferences push;
  final ExamSelection? selection;
  final String? examTitle, examDetails;
  final bool restoringPush;
  final Key? pushAlertsKey;
  final VoidCallback onChange, onLocalDeleted;
  @override
  State<SettingsScreen> createState() => _SettingsState();
}

class _SettingsState extends State<SettingsScreen> {
  final _detailRevision = ValueNotifier(0);
  bool _busy = false;
  String? _error;
  Future<void> Function()? _retryAction;
  String? _retrySuccess;
  bool _retryCelebrate = false;
  @override
  void dispose() {
    _detailRevision.dispose();
    super.dispose();
  }

  void _update(VoidCallback update) {
    if (!mounted) return;
    setState(update);
    _detailRevision.value++;
  }

  Future<void> _operation(
    Future<void> Function() action,
    String success, {
    bool celebrate = false,
  }) async {
    if (_busy || !mounted) return;
    _update(() {
      _busy = true;
      _error = null;
      _retryAction = null;
    });
    try {
      await action();
      if (mounted && celebrate) {
        _update(() {});
        await showDialog<void>(
          context: context,
          builder: (dialog) => KikoCelebration(
            results: false,
            title: 'Push alerts are on!',
            message: 'Kiko will help you keep up with new results and official updates for your selected exam.',
            actions: [
              FilledButton(
                onPressed: () => Navigator.pop(dialog),
                child: const Text('Done'),
              ),
            ],
          ),
        );
      } else if (mounted) {
        feedback(context, success);
      }
    } catch (error) {
      if (mounted) {
        _retryAction = action;
        _retrySuccess = success;
        _retryCelebrate = celebrate;
        _update(
          () => _error = error is PushFailure
              ? error.message
              : 'The operation could not be completed. Try again.',
        );
      }
    } finally {
      _update(() => _busy = false);
    }
  }

  Future<void> _push(bool enabled) async {
    if (enabled) {
      if (widget.selection == null) {
        feedback(context, 'Choose an exam and sitting before enabling alerts.');
        return;
      }
      final consent = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          scrollable: true,
          title: const Text('Enable push alerts?'),
          content: const Text(
            'Get notifications on this phone about published results, official exam updates, and verified schedule changes for your selected exam.\n\nResView saves your exam choice to send alerts to this phone. You can turn them off anytime in Settings.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text('Not now'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const Text('Continue'),
            ),
          ],
        ),
      );
      if (consent != true) return;
    }
    await _operation(
      () => enabled
          ? widget.push.enable(widget.selection!)
          : widget.push.disable(),
      enabled ? 'Push alerts turned on.' : 'Push alerts turned off.',
      celebrate: enabled,
    );
  }

  void _openDetails(String title, List<Widget> Function() contents) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => Scaffold(
          appBar: AppBar(
            leading: const DesignBackButton(),
            toolbarHeight: math.max(
              56,
              MediaQuery.textScalerOf(context).scale(28) + 16,
            ),
            title: Text(title),
          ),
          body: SafeArea(
            child: ListenableBuilder(
              listenable: _detailRevision,
              builder: (context, _) => SingleChildScrollView(
                padding: const EdgeInsets.all(screenGutter),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: maxContentWidth,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [...contents(), ..._operationStatus()],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _aboutDetails() => [
    const Text(
      'ResView helps you follow Philippine board exam results and announcements from the Professional Regulation Commission (PRC).',
    ),
    const SizedBox(height: 16),
    const Text(
      'Choose your exam to find its announcements and result lists in one place. Open the official sources, search supported result documents, and review earlier updates for your exam.',
    ),
    const SizedBox(height: 16),
    const Text(
      'Check the official publication carefully to confirm your result.',
    ),
    const SizedBox(height: 24),
    Text(
      'ResView saves your exam choice, bookmarks, and viewing history on this device. Google handles document searches, and optional alerts use the subscription details you agree to share.',
      style: Theme.of(context).textTheme.bodySmall,
    ),
  ];

  Future<void> _deleteLocalData() async {
    if (await confirmDelete(
      context,
      'Delete local data?',
      'Delete your saved exam selection, bookmarks, viewing history, saved alerts, and any files from earlier app versions. Server push preferences are managed separately.',
    )) {
      await _operation(() async {
        await widget.lists.clearAll();
        await widget.store.clearLocalValues(
          clearBookmarks: widget.bookmarks?.clearAll,
          clearHistory: widget.history?.clearAll,
          clearAlerts: widget.alerts?.clear,
        );
        widget.onLocalDeleted();
      }, 'Local data deleted.');
    }
  }

  Future<void> _openNotificationSettings() async {
    try {
      await const MethodChannel('org.resview/private')
          .invokeMethod<void>('notificationSettings');
    } catch (_) {
      if (mounted) {
        feedback(
          context,
          'Open this app’s notification settings in Android Settings.',
        );
      }
    }
  }

  List<Widget> _operationStatus() => [
    if (_busy)
      const Padding(
        padding: EdgeInsets.only(top: 16),
        child: LinearProgressIndicator(semanticsLabel: 'Updating preference'),
      ),
    if (_error != null) ...[
      const SizedBox(height: 12),
      Notice(
        'Action not completed',
        _error!,
        warning: true,
        action: Wrap(
          spacing: 8,
          children: [
            OutlinedButton(
              onPressed: _busy
                  ? null
                  : () => _operation(
                      _retryAction!,
                      _retrySuccess!,
                      celebrate: _retryCelebrate,
                    ),
              child: const Text('Retry'),
            ),
            if (_error!.startsWith('Notification permission denied'))
              TextButton(
                onPressed: _openNotificationSettings,
                child: const Text('Android notification settings'),
              ),
          ],
        ),
      ),
    ],
  ];

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Heading('Your exam', top: 0),
      ExamContextCard(
        title: widget.examTitle,
        details: widget.examDetails,
        onChoose: _busy ? null : widget.onChange,
        settings: true,
      ),
      const AppearancePreference(),
      const Heading('Alerts'),
      DesignCard(
        padding: EdgeInsets.zero,
        child: SwitchListTile(
          key: widget.pushAlertsKey,
          secondary: const DesignIcon(DesignGlyph.pushAlerts),
          title: const Text('Push alerts'),
          subtitle: Metadata(
            widget.restoringPush
                ? 'Checking alert settings…'
                : widget.push.status,
          ),
          value: widget.push.enabled,
          onChanged: _busy || widget.restoringPush ? null : _push,
        ),
      ),
      const SizedBox(height: 16),
      DesignCard(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            _SettingsRow(
              DesignGlyph.info,
              'About us',
              onTap: () => _openDetails('About us', _aboutDetails),
            ),
            const Divider(height: 1, indent: 8, endIndent: 8),
            _SettingsRow(
              DesignGlyph.delete,
              'Delete local data',
              destructive: true,
              onTap: _busy ? null : _deleteLocalData,
            ),
          ],
        ),
      ),
      ..._operationStatus(),
    ],
  );
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow(
    this.glyph,
    this.title, {
    required this.onTap,
    this.destructive = false,
  });

  final DesignGlyph glyph;
  final String title;
  final VoidCallback? onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final foreground = destructive ? colors.error : colors.onSurface;
    return ListTile(
      minTileHeight: 56,
      minVerticalPadding: 12,
      leading: DesignIcon(
        glyph,
        color: destructive ? colors.error : colors.onSurfaceVariant,
      ),
      title: Text(
        title,
        style: theme.textTheme.labelLarge?.copyWith(color: foreground),
      ),
      trailing: const DesignIcon(DesignGlyph.next, size: 20),
      enabled: onTap != null,
      onTap: onTap,
    );
  }
}
