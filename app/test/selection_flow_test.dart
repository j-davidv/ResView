import 'dart:async';

import 'package:app/domain/models.dart';
import 'package:app/main.dart';
import 'package:app/storage/private_store.dart';
import 'package:app/ui/exam_selection.dart';
import 'package:app/ui/motion.dart';
import 'package:app/ui/selection_feedback.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';
import 'package:url_launcher_platform_interface/link.dart';

import 'flows_test.dart' show TestRepository, TestListStore;

class _Launcher extends UrlLauncherPlatform {
  final urls = <String>[];
  @override
  LinkDelegate? get linkDelegate => null;
  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    urls.add(url);
    return true;
  }
}

class _DelayedCatalog extends TestRepository {
  _DelayedCatalog() : super(PublicationState.notReleased);
  final catalog = Completer<List<Exam>>();
  @override
  Future<List<Exam>> loadCatalog() => catalog.future;
}

Future<void> _apply(WidgetTester tester, TestRepository repository) async {
  await tester.pumpWidget(
    ExamApp(repository: repository, listStore: TestListStore()),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('Choose exam'));
  await tester.pumpAndSettle();
  expect(find.text('Choose sitting'), findsNothing);
  await tester.tap(find.text('Choose exam'));
  await tester.pumpAndSettle();
  expect(find.byType(TextField), findsOneWidget);
  await tester.tap(find.textContaining('TEST ONLY — Long'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Choose sitting'));
  await tester.pumpAndSettle();
  expect(find.byType(TextField), findsNothing); // Only exams have search.
  await tester.tap(find.textContaining('Overseas'));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text('View results'));
  await tester.tap(find.text('View results'));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({'introSeen': 'true'}));

  testWidgets(
    'catalog uses flying Kiko until data arrives; only exam dropdown searches',
    (tester) async {
      final repo = _DelayedCatalog();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ExamSelectionScreen(
                repository: repo,
                internetCheck: () async => true,
                onSelected: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(KikoProgressBar), findsOneWidget);
      expect(find.text('Choose sitting'), findsNothing);
      repo.catalog.complete([
        const Exam('alpha', 'Alpha exam'),
        const Exam('beta', 'Beta exam'),
      ]);
      await tester.pumpAndSettle();
      expect(find.byType(KikoProgressBar), findsNothing);
      await tester.tap(find.text('Choose exam'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'beta');
      await tester.pumpAndSettle();
      expect(find.text('Alpha exam'), findsNothing);
      expect(find.text('Beta exam'), findsOneWidget);
      await tester.tap(find.text('Beta exam'));
      await tester.pumpAndSettle();
      expect(find.text('Choose sitting'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      await tester.tap(find.text('Beta exam'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
      expect(find.text('Alpha exam'), findsOneWidget);
    },
  );

  testWidgets(
    'unreleased selection shows waiting Kiko and then publication status',
    (tester) async {
      final repo = TestRepository(PublicationState.notReleased)
        ..emptyHistory = true;
      await _apply(tester, repo);
      expect(find.text('Waiting for the results'), findsOneWidget);
      expect(find.byType(KikoCelebration), findsNothing);
      await tester.tap(find.text('View publication status'));
      await tester.pumpAndSettle();
      expect(find.text('Publication status'), findsOneWidget);
      expect(
        find.text('No verified result announcement found'),
        findsOneWidget,
      );
      expect(
        await PrivateStore().readSelection(),
        const ExamSelection('test-only', 'test-sitting', 'general'),
      );
    },
  );

  for (final passers in [true, false]) {
    testWidgets(
      'released selection opens the correct ${passers ? 'passers list' : 'PRC announcement'} and records history',
      (tester) async {
        final previous = UrlLauncherPlatform.instance;
        final launcher = _Launcher();
        UrlLauncherPlatform.instance = launcher;
        addTearDown(() => UrlLauncherPlatform.instance = previous);
        await _apply(
          tester,
          TestRepository(PublicationState.validationPending),
        );
        expect(find.text('Your exam results are here!'), findsOneWidget);
        final popup = find.byType(KikoCelebration);
        await tester.tap(
          find.descendant(
            of: popup,
            matching: find.text(
              passers ? 'View list of passers' : 'PRC announcement',
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          launcher.urls.single,
          passers
              ? 'https://drive.google.com/file/d/TESTONLY123/view'
              : 'https://www.prc.gov.ph/article/test-only',
        );
        expect(find.byType(KikoCelebration), findsNothing);
        expect(find.text('Publication status'), findsOneWidget);
        expect(
          (await PrivateStore().readHistory()).single.url.toString(),
          launcher.urls.single,
        );
      },
      variant: TargetPlatformVariant.only(TargetPlatform.windows),
    );
  }

  testWidgets(
    'failed metadata read shows recovery without claiming unreleased results',
    (tester) async {
      final repo = TestRepository(PublicationState.notReleased)
        ..emptyHistory = true
        ..metadataUnavailable = true;
      await _apply(tester, repo);
      expect(find.text('Waiting for the results'), findsNothing);
      expect(find.text('Your exam results are here!'), findsNothing);
      expect(find.text("Couldn't refresh"), findsOneWidget);
    },
  );

  test(
    'newer announcement without a list never borrows an older release list',
    () {
      Publication article(String id, int day, {bool list = false}) =>
          Publication(
            id: id,
            title: id,
            url: Uri.parse('https://www.prc.gov.ph/article/$id'),
            publishedAtUtc: DateTime.utc(2026, 12, day),
            documents: {
              if (list)
                Uri.parse('https://drive.google.com/file/d/TESTONLY123/view'):
                    'Successful-examinee list',
            },
          );
      final sources = SelectionResultSources.from(null, [
        article('older', 1, list: true),
        article('newer', 2),
      ]);
      expect(
        sources.announcement.toString(),
        'https://www.prc.gov.ph/article/newer',
      );
      expect(sources.documents, isEmpty);
    },
  );

  testWidgets('stacked bookmark buttons stay centered at large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(Brightness.dark),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: const TextScaler.linear(2),
            disableAnimations: true,
          ),
          child: child!,
        ),
        home: const Scaffold(body: KikoCelebration(results: false)),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.getCenter(find.text('Done')).dx, closeTo(160, 1));
    expect(tester.getCenter(find.text('View bookmarks')).dx, closeTo(160, 1));
    expect(tester.takeException(), isNull);
  });
}
