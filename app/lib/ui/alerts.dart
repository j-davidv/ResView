import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../alerts/alert_inbox.dart';
import '../alerts/exam_alert.dart';
import '../domain/models.dart';
import 'design.dart';
import 'kiko_section_header.dart';

class AlertsScreen extends StatelessWidget {
  const AlertsScreen({
    required this.inbox,
    required this.selection,
    required this.onOpen,
    this.onRefresh,
    super.key,
  });
  final AlertInbox inbox;
  final ExamSelection selection;
  final ValueChanged<ExamAlert> onOpen;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      toolbarHeight: math.max(
        64,
        MediaQuery.textScalerOf(context).scale(28) + 8,
      ),
      title: const KikoSectionHeader(KikoSection.alerts),
    ),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: inbox,
        builder: (context, _) {
          final items = inbox.forSelection(selection);
          final list = ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(screenGutter),
            itemCount: items.isEmpty ? 1 : items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              if (items.isEmpty) {
                return const Text(
                  'New results, official exam updates, and verified schedule changes will appear here for your selected exam.',
                );
              }
              final item = items[index];
              return Card(
                child: ListTile(
                  isThreeLine: true,
                  leading: const DesignIcon(DesignGlyph.pushAlerts),
                  title: Text(item.title),
                  subtitle: Text('${item.label}\n${sourceTime(item.posted)}'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => onOpen(item),
                ),
              );
            },
          );
          final refresh = onRefresh;
          if (refresh == null) return list;
          return RefreshIndicator(
            color: Theme.of(context).colorScheme.primary,
            backgroundColor: Theme.of(context).colorScheme.surface,
            semanticsLabel: 'Pull to refresh alerts',
            onRefresh: refresh,
            child: list,
          );
        },
      ),
    ),
  );
}
