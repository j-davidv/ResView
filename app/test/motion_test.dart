import 'dart:async';
import 'dart:convert';

import 'package:app/alerts/alert_inbox.dart';
import 'package:app/alerts/exam_alert.dart';
import 'package:app/alerts/phone_alerts.dart';
import 'package:app/domain/bookmark.dart';
import 'package:app/domain/models.dart';
import 'package:app/main.dart';
import 'package:app/storage/bookmark_library.dart';
import 'package:app/storage/private_store.dart';
import 'package:app/ui/appearance.dart';
import 'package:app/ui/exam_selection.dart';
import 'package:app/ui/motion.dart';
import 'package:app/ui/shared.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'flows_test.dart' show TestRepository, TestListStore;

const _selection = ExamSelection('test-only', 'test-sitting', 'general');
ExamAlert _alert({
  AlertKind kind = AlertKind.result,
  String id = 'result',
  ExamSelection selection = _selection,
}) => ExamAlert(
  id: id,
  kind: kind,
  title: 'TEST ONLY new result',
  url: Uri.parse('https://www.prc.gov.ph/article/$id'),
  selection: selection,
  posted: DateTime.now().toUtc().subtract(const Duration(minutes: 1)),
);

class _PhoneAlerts extends PhoneAlerts {
  late Future<void> Function(ExamAlert) receive, open;
  @override
  Future<void> start({
    required Future<void> Function(ExamAlert) onReceive,
    required Future<void> Function(ExamAlert) onOpen,
  }) async {
    receive = onReceive;
    open = onOpen;
  }
}

class _DelayedStore extends PrivateStore {
  final gate = Completer<void>();
  bool fail = false;
  @override
  Future<void> saveBookmarks(List<BookmarkItem> items) async {
    await gate.future;
    if (fail) throw StateError('TEST ONLY write failed');
    await super.saveBookmarks(items);
  }
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  testWidgets(
    'offline catalog has crying Kiko and Retry recovers after reconnect',
    (tester) async {
      var connected = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ExamSelectionScreen(
                repository: TestRepository(PublicationState.notReleased),
                internetCheck: () async => connected,
                onSelected: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('You’re offline'), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is Image &&
              w.image is AssetImage &&
              (w.image as AssetImage).assetName.endsWith('kiko-crying.png'),
        ),
        findsOneWidget,
      );
      expect(find.text('Exam catalog unavailable'), findsNothing);
      connected = true;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('You’re offline'), findsNothing);
      expect(find.text('Choose exam'), findsOneWidget);
    },
  );

  testWidgets(
    'service failures with internet keep the separate service message',
    (tester) async {
      final repo = TestRepository(PublicationState.notReleased)
        ..catalogUnavailable = true;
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
      await tester.pumpAndSettle();
      expect(find.text('Exam catalog unavailable'), findsOneWidget);
      expect(find.text('You’re offline'), findsNothing);
    },
  );

  test('result receipts survive restart, coalesce duplicates, and exclude other alert kinds', () async {
    final store = PrivateStore();
    final inbox = AlertInbox(store);
    await inbox.receive(_alert()); // Inbox observations alone are quiet.
    expect(inbox.pendingResults(_selection), isEmpty);
    await inbox.receive(_alert(), celebrate: true);
    await inbox.receive(_alert(), celebrate: true);
    await inbox.receive(
      _alert(kind: AlertKind.announcement, id: 'notice'),
      celebrate: true,
    );
    final restored = AlertInbox(store);
    await restored.load();
    expect(restored.pendingResults(_selection), hasLength(1));
    await restored.acknowledgeCelebration(_alert());
    final reopened = AlertInbox(store);
    await reopened.receive(_alert(), celebrate: true);
    expect(reopened.pendingResults(_selection), isEmpty);
    await reopened.clear();
    expect((await store.readAlertState())['pendingResults'], isEmpty);
  });

  for (final fails in [false, true]) {
    testWidgets(
      'bookmark applause waits for a successful durable save (failure: $fails)',
      (tester) async {
        final store = _DelayedStore()..fail = fails;
        final library = BookmarkLibrary(store);
        await library.load();
        final item = BookmarkItem(
          id: 'source',
          kind: BookmarkKind.announcement,
          examId: 'exam',
          examName: 'TEST ONLY exam',
          title: 'TEST ONLY source',
          url: Uri.parse('https://www.prc.gov.ph/article/source'),
          savedAtUtc: DateTime.utc(2026),
        );
        var opened = false;
        await tester.pumpWidget(
          AppAppearance(
            home: Builder(
              builder: (context) {
                AppActionsScope.maybeOf(context)!.openBookmarks = () =>
                    opened = true;
                return Scaffold(
                  body: BookmarkToggleButton(library: library, item: item),
                );
              },
            ),
          ),
        );
        await tester.tap(find.byType(IconButton));
        await tester.pump();
        expect(find.byType(KikoCelebration), findsNothing);
        store.gate.complete();
        await tester.pumpAndSettle();
        if (fails) {
          expect(find.byType(KikoCelebration), findsNothing);
          expect(
            find.text('Bookmark could not be updated. Try again.'),
            findsOneWidget,
          );
        } else {
          expect(find.text('Saved to bookmarks!'), findsOneWidget);
          expect(await store.readBookmarks(), hasLength(1));
          await tester.tap(find.text('View bookmarks'));
          await tester.pumpAndSettle();
          expect(opened, isTrue);
          // Removing an existing bookmark never starts a success burst.
          await tester.tap(find.byType(IconButton));
          await tester.pumpAndSettle();
          expect(find.byType(KikoCelebration), findsNothing);
          expect(find.text('Bookmark removed.'), findsOneWidget);
        }
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets(
    'new result push waits for welcome and a duplicate open does not replay it',
    (tester) async {
      FlutterSecureStorage.setMockInitialValues({
        'introSeen': 'true',
        'selection': jsonEncode(_selection.toJson()),
      });
      final alerts = _PhoneAlerts();
      await tester.pumpWidget(
        ExamApp(
          repository: TestRepository(PublicationState.notReleased),
          listStore: TestListStore(),
          phoneAlerts: alerts,
        ),
      );
      await tester.pump();
      await alerts.receive(_alert());
      await tester.pump();
      expect(find.text('The results are here!'), findsNothing);
      await tester.pump(const Duration(milliseconds: 1600));
      await tester.pumpAndSettle();
      expect(find.text('The results are here!'), findsOneWidget);
      await alerts.receive(_alert());
      await alerts.open(_alert());
      await tester.pumpAndSettle();
      expect(find.byType(KikoCelebration), findsOneWidget);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      await alerts.receive(_alert());
      await alerts.receive(
        _alert(selection: const ExamSelection('other', 'other', 'general')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(KikoCelebration), findsNothing);
    },
  );

  testWidgets(
    'theme choice persists and reduced motion changes appearance immediately',
    (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await tester.pumpWidget(
        ExamApp(
          repository: TestRepository(PublicationState.notReleased),
          listStore: TestListStore(),
        ),
      );
      await tester.pump();
      await tester.tap(find.text('Get started'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Switch to dark theme'));
      await tester.pumpAndSettle();
      expect(await PrivateStore().readThemeMode(), 'dark');
      expect(find.byTooltip('Switch to light theme'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(
        ExamApp(
          repository: TestRepository(PublicationState.notReleased),
          listStore: TestListStore(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byTooltip('Switch to light theme'), findsOneWidget);
    },
  );

  testWidgets('updates flight stops when loading widget is removed', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: KikoProgressBar(label: 'Checking exam updates')),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    final first = tester.getTopLeft(find.byType(KikoPose));
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.getTopLeft(find.byType(KikoPose)).dx, greaterThan(first.dx));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('theme reveal completes and remains usable for another switch', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({'introSeen': 'true'});
    await tester.pumpWidget(
      ExamApp(
        repository: TestRepository(PublicationState.notReleased),
        listStore: TestListStore(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.byTooltip('Switch to dark theme'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(await PrivateStore().readThemeMode(), 'dark');
    expect(
      tester
          .widget<IconButton>(
            find.byWidgetPredicate(
              (w) => w is IconButton && w.tooltip == 'Switch to light theme',
            ),
          )
          .onPressed,
      isNull,
    );
    await tester.runAsync(() async {
      await tester.pumpAndSettle();
      await Future<void>.delayed(const Duration(milliseconds: 10));
      await tester.pumpAndSettle();
    });
    expect(
      tester
          .widget<IconButton>(
            find.byWidgetPredicate(
              (w) => w is IconButton && w.tooltip == 'Switch to light theme',
            ),
          )
          .onPressed,
      isNotNull,
    );
    await tester.runAsync(() async {
      await tester.tap(find.byTooltip('Switch to light theme'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.pumpAndSettle();
      await Future<void>.delayed(const Duration(milliseconds: 10));
      await tester.pumpAndSettle();
    });
    expect(await PrivateStore().readThemeMode(), 'light');
    expect(tester.takeException(), isNull);
  });
}
