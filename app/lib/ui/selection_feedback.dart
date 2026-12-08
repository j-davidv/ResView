import 'package:flutter/material.dart';

import '../domain/models.dart';
import 'motion.dart';
import 'kiko_dialog.dart';

enum SelectionResultAction { passers, announcement }

/// Use the current publication's links; never substitute an older release's list.
class SelectionResultSources {
  SelectionResultSources({
    required this.released,
    required this.documents,
    this.announcement,
    this.publication,
    this.version,
  });
  final bool released;
  final Map<Uri, String> documents;
  final Uri? announcement;
  final Publication? publication;
  final ResultVersion? version;

  factory SelectionResultSources.from(
    ResultVersion? version,
    List<Publication> publications,
  ) {
    final sorted = [...publications]
      ..sort((a, b) => b.publishedAtUtc.compareTo(a.publishedAtUtc));
    String identity(Uri uri) => uri
        .replace(
          host: uri.host == 'prc.gov.ph' ? 'www.prc.gov.ph' : uri.host,
          path: uri.path.replaceFirst('/index.php/', '/'),
        )
        .toString();
    final article = version?.publicationUrl;
    final matching = article == null
        ? sorted.firstOrNull
        : sorted.where((p) => identity(p.url) == identity(article)).firstOrNull;
    final featuredUrl = article ?? matching?.url;
    final released =
        sorted.isNotEmpty ||
        (version != null && version.state != PublicationState.notReleased);
    final documents = <Uri, String>{
      if (released && version?.documentUrl != null)
        version!.documentUrl!: 'Successful-examinee list',
      for (final p in sorted)
        if (featuredUrl != null && identity(p.url) == identity(featuredUrl))
          ...p.documents,
    };
    return SelectionResultSources(
      released: released,
      documents: documents,
      announcement: featuredUrl,
      publication: matching,
      version: version,
    );
  }
}

Future<SelectionResultAction?> showSelectionResultFeedback(
  BuildContext context,
  SelectionResultSources sources,
) => showDialog<SelectionResultAction>(
  context: context,
  builder: (dialog) {
    if (!sources.released) {
      return AlertDialog(
        scrollable: true,
        titlePadding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        title: const KikoDialogTitle('Waiting for the results'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'assets/mascot/kiko.png',
              width: 160,
              height: 160,
              semanticLabel: 'Kiko is waiting with you',
            ),
            const SizedBox(height: 12),
            const Text(
              'No verified PRC result announcement was found for your selected sitting. Check its publication status and official sources for updates.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text(
              'View publication status',
              textAlign: TextAlign.center,
            ),
          ),
        ],
      );
    }
    return KikoCelebration(
      results: true,
      title: 'Your exam results are here!',
      message: sources.documents.isEmpty
          ? 'An official result is available. A direct passers-list link has not been confirmed in the catalog yet. Open the PRC announcement for details.'
          : 'Open the official list of passers or read the PRC announcement. Publication status remains available below.',
      actions: [
        OutlinedButton(
          onPressed: sources.announcement == null
              ? null
              : () => Navigator.pop(dialog, SelectionResultAction.announcement),
          child: const Text('PRC announcement', textAlign: TextAlign.center),
        ),
        FilledButton(
          onPressed: sources.documents.isEmpty
              ? null
              : () => Navigator.pop(dialog, SelectionResultAction.passers),
          child: const Text(
            'View list of passers',
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
  },
);

Future<Uri?> choosePassersList(
  BuildContext context,
  Map<Uri, String> documents,
) async {
  if (documents.length == 1) return documents.keys.single;
  if (documents.isEmpty) return null;
  return showDialog<Uri>(
    context: context,
    builder: (dialog) => AlertDialog(
      scrollable: true,
      title: const Text('Choose a passers list'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (index, entry) in documents.entries.indexed)
            ListTile(
              title: Text(
                '${entry.value}${entry.value.toLowerCase() == 'successful-examinee list' ? ' ${index + 1}' : ''}',
              ),
              onTap: () => Navigator.pop(dialog, entry.key),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialog),
          child: const Text('Cancel'),
        ),
      ],
    ),
  );
}
