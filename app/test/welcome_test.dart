import 'package:app/data/firestore_repository.dart';
import 'package:app/main.dart';
import 'package:app/ui/kiko.dart';
import 'package:app/ui/launch.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'flows_test.dart' show TestListStore;

Widget testApp({bool openedFromHistory = false}) => ExamApp(
  repository: FirestoreExamRepository(null),
  listStore: TestListStore(),
  openedFromHistory: openedFromHistory,
);

void main() {
  testWidgets('first use waits for an explicit start, even with animation', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({});
    await tester.pumpWidget(testApp());
    await tester.pump();
    await tester.pump(const Duration(seconds: 5));
    expect(find.text('Get started'), findsOneWidget);
    expect(find.byType(KikoMascot), findsOneWidget);
    expect(await const FlutterSecureStorage().read(key: 'introSeen'), isNull);
    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();
    expect(find.byType(WelcomeScreen), findsNothing);
    expect(await const FlutterSecureStorage().read(key: 'introSeen'), 'true');
    expect(find.text('Choose exam'), findsOneWidget);
  });

  testWidgets(
    'fresh returning launches wait 1.6 seconds; resume keeps the tab',
    (tester) async {
      FlutterSecureStorage.setMockInitialValues({'introSeen': 'true'});
      await tester.pumpWidget(testApp());
      await tester.pump();
      expect(find.text('Opening ResView…'), findsOneWidget);
      expect(find.text('Get started'), findsNothing);
      await tester.pump(const Duration(milliseconds: 1500));
      expect(find.byType(WelcomeScreen), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
      expect(find.byType(WelcomeScreen), findsNothing);
      await tester.tap(find.text('Bookmarks').last);
      await tester.pumpAndSettle();
      expect(find.text('Nothing saved yet'), findsOneWidget);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.byType(WelcomeScreen), findsNothing);
      expect(find.text('Nothing saved yet'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(testApp());
      await tester.pump();
      expect(find.byType(WelcomeScreen), findsOneWidget);
      expect(find.text('Get started'), findsNothing);
      await tester.pumpAndSettle();
    },
  );

  testWidgets('a restored Android task skips the welcome for returning users', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({'introSeen': 'true'});
    await tester.pumpWidget(testApp(openedFromHistory: true));
    expect(find.byType(WelcomeScreen), findsNothing);
    await tester.pumpAndSettle();
    expect(find.byType(WelcomeScreen), findsNothing);
    expect(find.text('Choose exam'), findsOneWidget);
  });

  for (final size in [const Size(320, 800), const Size(800, 360)]) {
    testWidgets('welcome keeps Get started usable at 200% text on $size', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      var started = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(Brightness.light),
          home: WelcomeScreen(onGetStarted: () => started = true),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.binding.hasScheduledFrame, isFalse);
      final button = find.text('Get started');
      expect(tester.getRect(button).bottom, lessThanOrEqualTo(size.height));
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(started, isTrue);
      expect(tester.takeException(), isNull);
    });
  }
}
