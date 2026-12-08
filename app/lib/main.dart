import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import 'alerts/push_preferences.dart';
import 'alerts/alert_inbox.dart';
import 'alerts/exam_alert.dart';
import 'alerts/phone_alerts.dart';
import 'ui/alerts.dart';
import 'ui/appearance.dart';
import 'ui/motion.dart';
import 'data/exam_repository.dart';
import 'data/app_launch_origin.dart';
import 'data/firestore_repository.dart';
import 'domain/models.dart';
import 'domain/history.dart';
import 'storage/private_store.dart';
import 'storage/list_store.dart';
import 'storage/bookmark_library.dart';
import 'storage/history_library.dart';
import 'ui/design.dart';
import 'ui/bookmarks.dart';
import 'ui/exam_selection.dart';
import 'ui/history.dart';
import 'ui/kiko_dialog.dart';
import 'ui/kiko_section_header.dart';
import 'ui/launch.dart';
import 'ui/results.dart';
import 'ui/selection_feedback.dart';
import 'ui/settings.dart';
import 'ui/shared.dart';
import 'ui/shell.dart';
import 'ui/updates.dart';

export 'ui/design.dart' show appTheme;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const project = String.fromEnvironment('FIREBASE_PROJECT_ID');
  try {
    if (project.isNotEmpty) {
      await Firebase.initializeApp(
        options: const FirebaseOptions(
          apiKey: String.fromEnvironment('FIREBASE_API_KEY'),
          appId: String.fromEnvironment('FIREBASE_APP_ID'),
          messagingSenderId: String.fromEnvironment('FIREBASE_SENDER_ID'),
          projectId: project,
        ),
      );
    } else {
      // Supports the native Android configuration produced by FlutterFire.
      await Firebase.initializeApp();
    }
    await FirebaseMessaging.instance.setAutoInitEnabled(false);
  } catch (_) {
    // Public browsing and local alerts remain available without phone setup.
  }
  final openedFromHistory = await AppLaunchOrigin.wasOpenedFromHistory();
  runApp(ExamApp(openedFromHistory: openedFromHistory));
}

class ExamApp extends StatelessWidget {
  const ExamApp({
    this.repository,
    this.listStore,
    this.phoneAlerts,
    this.openedFromHistory = false,
    this.advisoryPilot = const bool.fromEnvironment(
      'RESVIEW_EXAM_UPDATES',
      defaultValue: true,
    ),
    super.key,
  });
  final bool advisoryPilot;
  final ExamRepository? repository;
  final ListStore? listStore;
  final PhoneAlerts? phoneAlerts;
  final bool openedFromHistory;
  @override
  Widget build(BuildContext context) => AppAppearance(
    home: _ExamHome(
      lists: listStore,
      alerts: phoneAlerts,
      openedFromHistory: openedFromHistory,
      advisoryPilot: advisoryPilot,
      repository: repository ?? FirestoreExamRepository.fromEnvironment(),
    ),
  );
}

class _ExamHome extends StatefulWidget {
  const _ExamHome({
    required this.repository,
    required this.advisoryPilot,
    this.lists,
    this.alerts,
    required this.openedFromHistory,
  });
  final bool advisoryPilot;
  final ExamRepository repository;
  final ListStore? lists;
  final PhoneAlerts? alerts;
  final bool openedFromHistory;
  @override
  State<_ExamHome> createState() => _ExamHomeState();
}

class _ExamHomeState extends State<_ExamHome> with WidgetsBindingObserver {
  final _store = PrivateStore();
  final _pushAlertsTile = GlobalKey();
  late final _bookmarks = BookmarkLibrary(_store);
  late final _history = HistoryLibrary(_store);
  late final _lists = widget.lists ?? ListStore();
  late final _push = PushPreferences(store: _store);
  late final _inbox = AlertInbox(_store);
  late final _phoneAlerts = widget.alerts ?? PhoneAlerts();
  int _destination = 0, _generation = 0;
  int _previousDestination = 0;
  int _advisoryRevision = 0;
  bool get _inUpdates => widget.advisoryPilot && _destination == 1;
  bool get _inBookmarks => _destination == (widget.advisoryPilot ? 2 : 1);
  bool get _inHistory => _destination == (widget.advisoryPilot ? 3 : 2);
  bool get _inSettings => _destination == (widget.advisoryPilot ? 4 : 3);
  SelectedExam? _selected;
  ResultVersion? _version;
  ResultMonitorStatus? _monitorStatus;
  bool _hasResultsSnapshot = false;
  bool get _hasResultsInformation =>
      _hasResultsSnapshot || _version != null || _publications.isNotEmpty;
  List<Publication> _publications = [];
  bool _loading = false, _failed = false;
  String? _localError;
  bool _readingLaunch = true, _showLaunchProgress = false;
  bool _showWelcome = false, _savingIntro = false, _launchReadFailed = false;
  bool _introSeen = false;
  bool _restoringSelection = false, _restoringPush = true;
  ExamSelection? _selectionToRetry;
  String? _introError;
  Timer? _launchProgress;
  Timer? _welcomeTimer;
  AppActions? _actions;
  bool _drainScheduled = false, _celebratingResult = false;
  String? _celebratingId;
  int _selectingExams = 0;
  bool get _selectingExam => _selectingExams > 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _actions = AppActionsScope.maybeOf(context);
    _actions?.openBookmarks = _openBookmarks;
    _actions?.routeChanged = _scheduleResultCelebration;
  }

  void _openBookmarks() {
    if (!mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
    setState(() => _destination = widget.advisoryPilot ? 2 : 1);
  }

  void _scheduleResultCelebration() {
    if (!mounted ||
        _drainScheduled ||
        _celebratingResult ||
        _selectingExam ||
        _showWelcome ||
        _readingLaunch ||
        _selected == null ||
        _actions?.atHome != true ||
        _inbox.pendingResults(_selected!.selection).isEmpty) {
      return;
    }
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (lifecycle != null && lifecycle != AppLifecycleState.resumed) return;
    _drainScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _drainScheduled = false;
      if (mounted) unawaited(_celebrateNextResult());
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Future<void> _celebrateNextResult() async {
    if (_celebratingResult ||
        _showWelcome ||
        _selected == null ||
        _actions?.atHome != true) {
      return;
    }
    final pending = _inbox.pendingResults(_selected!.selection);
    if (pending.isEmpty) return;
    final alert = pending.first;
    _celebratingResult = true;
    _celebratingId = alert.url.toString();
    try {
      final view = await showKikoCelebration(context, results: true);
      await _inbox.acknowledgeCelebration(alert);
      if (view == true && mounted && _selected?.selection == alert.selection) {
        await _inbox.markRead(alert.selection, id: alert.id);
        if (!mounted) return;
        setState(() => _destination = 0);
        unawaited(_refresh());
        await openSource(context, alert.url);
      }
    } catch (_) {
      // A failed local write keeps the result pending for the next visit.
    } finally {
      _celebratingResult = false;
      _celebratingId = null;
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _inbox.addListener(_alertsChanged);
    unawaited(_inbox.load().catchError((Object _) {}));
    unawaited(
      _phoneAlerts
          .start(onReceive: _receiveAlert, onOpen: _openAlert)
          .catchError((Object _) {}),
    );
    _restoreLaunch();
    _restorePush();
    _restoreBookmarks();
    _restoreHistory();
  }

  Future<void> _restoreLaunch() async {
    _launchProgress?.cancel();
    _welcomeTimer?.cancel();
    _launchProgress = Timer(const Duration(milliseconds: 400), () {
      if (mounted && _readingLaunch) {
        setState(() => _showLaunchProgress = true);
      }
    });
    try {
      final introSeen = await _store.readIntroSeen();
      final selection = introSeen ? await _store.readSelection() : null;
      await _cleanupLists();
      if (!mounted) return;
      setState(() {
        _introSeen = introSeen;
        _showWelcome = !introSeen || !widget.openedFromHistory;
        _launchReadFailed = false;
        _readingLaunch = false;
      });
      if (selection != null) unawaited(_restoreSelection(selection));
      if (introSeen && !widget.openedFromHistory) {
        _welcomeTimer = Timer(const Duration(milliseconds: 1600), () {
          if (mounted) setState(() => _showWelcome = false);
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _launchReadFailed = true;
          _readingLaunch = false;
        });
      }
    } finally {
      _launchProgress?.cancel();
    }
  }

  Future<void> _finishIntro() async {
    if (_savingIntro) return;
    setState(() {
      _savingIntro = true;
      _introError = null;
    });
    try {
      await _store.markIntroSeen();
    } catch (_) {
      if (mounted) {
        setState(() {
          _savingIntro = false;
          _introError = 'The introduction could not be saved. Try again.';
        });
      }
      return;
    }
    if (!mounted) return;
    setState(() {
      _savingIntro = false;
      _introSeen = true;
      _showWelcome = false;
    });
    final selection = await _readExistingSelection();
    if (!mounted) return;
    // Completing onboarding must also retain the exact selection from an
    // earlier installation of the app.
    if (selection != null) unawaited(_restoreSelection(selection));
  }

  Future<ExamSelection?> _readExistingSelection() async {
    try {
      return await _store.readSelection();
    } catch (_) {
      if (mounted) setState(() => _launchReadFailed = true);
      return null;
    }
  }

  Future<void> _retryLaunch() async {
    setState(() {
      _readingLaunch = true;
      _showLaunchProgress = false;
    });
    await _restoreLaunch();
  }

  Future<void> _cleanupLists() async {
    try {
      await _store.deleteName();
      await _lists.clearAll();
    } catch (_) {
      if (mounted) {
        setState(
          () => _localError = 'Data from the retired name checker could not be removed. Retry deleting local data in Settings.',
        );
      }
    }
  }

  Future<void> _restoreBookmarks() => _bookmarks.load();
  Future<void> _restoreHistory() => _history.load();

  void _alertsChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _scheduleResultCelebration();
    if (state == AppLifecycleState.resumed && _selected != null && !_loading) {
      unawaited(_refresh());
    }
  }

  Future<void> _receiveAlert(ExamAlert alert) async {
    final selection = _selected?.selection ?? await _store.readSelection();
    // A queued message for an old exam must not interrupt a new selection.
    if (selection == alert.selection) {
      await _inbox.receive(alert, celebrate: true);
      _scheduleResultCelebration();
    }
  }

  Future<void> _openAlert(ExamAlert alert) async {
    final selection = _selected?.selection ?? await _store.readSelection();
    if (!mounted || selection != alert.selection) return;
    if (alert.kind == AlertKind.result &&
        (_celebratingId == alert.url.toString() ||
            _inbox.isCelebrationPending(alert))) {
      if (!_celebratingResult) {
        Navigator.of(context).popUntil((route) => route.isFirst);
        _scheduleResultCelebration();
      }
      return;
    }
    await _inbox.markRead(alert.selection, id: alert.id);
    if (mounted) await openSource(context, alert.url);
  }

  void _openPushSettings() {
    if (!_inSettings) {
      setState(() {
        _previousDestination = _destination;
        _destination = widget.advisoryPilot ? 4 : 3;
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_inSettings) return;
      final tile = _pushAlertsTile.currentContext;
      if (tile == null) return;
      unawaited(
        Scrollable.ensureVisible(
          tile,
          alignment: .3,
          duration: MediaQuery.disableAnimationsOf(tile)
              ? Duration.zero
              : const Duration(milliseconds: 220),
        ),
      );
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Future<void> _openAlertsFromBell() async {
    if (_restoringPush) {
      feedback(context, 'Checking alert settings…');
      return;
    }
    final selection = _selected?.selection;
    if (_push.enabled && selection != null) {
      await _showAlerts();
      return;
    }
    final hasSavedAlerts =
        selection != null && _inbox.forSelection(selection).isNotEmpty;
    final openSettings = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        titlePadding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        title: const KikoDialogTitle('Enable push alerts'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              KikoSection.alerts.artwork,
              width: 150,
              height: 150,
              fit: BoxFit.contain,
              excludeFromSemantics: true,
            ),
            const SizedBox(height: 12),
            Text(
              selection == null
                  ? 'Choose an exam and sitting in Settings, then turn on Push alerts.'
                  : 'Turn on Push alerts in Settings to get notifications when results and official updates arrive.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
        actionsAlignment: MainAxisAlignment.center,
        actionsOverflowAlignment: OverflowBarAlignment.center,
        actions: [
          if (hasSavedAlerts)
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text('View saved alerts'),
            ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Enable alerts'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (openSettings == true) _openPushSettings();
    if (openSettings == false) await _showAlerts();
  }

  Future<void> _showAlerts() async {
    final selection = _selected?.selection;
    if (selection == null) return;
    await _inbox.markRead(selection);
    if (!mounted) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => AlertsScreen(
          inbox: _inbox,
          selection: selection,
          onRefresh: () => _refreshAlerts(selection),
          onOpen: (alert) => unawaited(_openAlert(alert)),
        ),
      ),
    );
  }

  void _observeUpdates(AdvisoryFeed feed) {
    final selected = _selected;
    if (selected == null) return;
    unawaited(
      _inbox
          .observe(
            selection: selected.selection,
            sitting: selected.sitting,
            publications: _publications,
            feed: feed,
          )
          .catchError((Object _) {}),
    );
  }

  Future<void> _restorePush() async {
    try {
      await _push.restore();
    } catch (_) {
      if (mounted) {
        setState(
          () => _localError = 'Saved alert preferences could not be restored.',
        );
      }
    } finally {
      if (mounted) setState(() => _restoringPush = false);
    }
  }

  Future<void> _restoreSelection(ExamSelection selection) async {
    final generation = ++_generation;
    setState(() {
      _restoringSelection = true;
      _selectionToRetry = null;
    });
    try {
      final exams = await widget.repository.loadCatalog();
      final exam = exams.where((e) => e.id == selection.examId).firstOrNull;
      if (exam == null || !mounted || generation != _generation) return;
      final sittings = await widget.repository.loadSittings(selection.examId);
      if (!mounted || generation != _generation) return;
      final sitting = sittings
          .where(
            (s) => s.id == selection.sittingId && s.examId == selection.examId,
          )
          .firstOrNull;
      if (sitting != null &&
          sitting.categories.containsKey(selection.categoryId)) {
        _selected = SelectedExam(exam, sitting, selection.categoryId);
      }
    } catch (_) {
      if (mounted && generation == _generation) _selectionToRetry = selection;
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _restoringSelection = false);
        if (_selected != null) unawaited(_refresh());
      }
    }
  }

  @override
  void dispose() {
    _actions?.openBookmarks = null;
    _actions?.routeChanged = null;
    WidgetsBinding.instance.removeObserver(this);
    _phoneAlerts.dispose();
    _inbox.removeListener(_alertsChanged);
    _inbox.dispose();
    _launchProgress?.cancel();
    _welcomeTimer?.cancel();
    _push.dispose();
    _bookmarks.dispose();
    _history.dispose();
    super.dispose();
  }

  Future<void> _select(SelectedExam selected) async {
    _selectingExams++;
    try {
      final generation = ++_generation;
      setState(() {
        _destination = 0;
        _selected = selected;
        _version = null;
        _monitorStatus = null;
        _hasResultsSnapshot = false;
        _publications = [];
        _restoringSelection = false;
        _selectionToRetry = null;
        _loading = true;
        _failed = false;
      });
      try {
        await _store.saveSelection(selected.selection);
      } catch (_) {
        if (mounted) {
          feedback(
            context,
            'Selection could not be saved. It remains available for this session.',
          );
        }
      }
      if (!mounted || generation != _generation) return;
      try {
        await _push.updateSelection(selected.selection);
      } catch (_) {
        if (mounted) {
          feedback(
            context,
            'Your exam was saved. Reconnect phone alerts in Settings.',
          );
        }
      }
      if (mounted && generation == _generation) await _refresh();
      if (mounted &&
          _generation == generation + 1 &&
          _selected?.selection == selected.selection &&
          !_failed &&
          _hasResultsSnapshot &&
          _destination == 0 &&
          _actions?.atHome == true) {
        await _selectionFeedback(selected);
      }
    } finally {
      _selectingExams--;
      _scheduleResultCelebration();
    }
  }

  Future<void> _selectionFeedback(SelectedExam selected) async {
    final sources = SelectionResultSources.from(_version, _publications);
    final choice = await showSelectionResultFeedback(context, sources);
    if (!mounted ||
        _selected?.selection != selected.selection ||
        choice == null) {
      return;
    }
    final uri = choice == SelectionResultAction.announcement
        ? sources.announcement
        : await choosePassersList(context, sources.documents);
    if (uri == null || !mounted) return;
    final version = sources.version;
    final entry = HistoryEntry(
      sourceId:
          sources.publication?.id ??
          (version == null
              ? uri.toString()
              : '${version.selection.examId}:${version.selection.sittingId}:${version.selection.categoryId}:${version.documentVersion}'),
      kind: HistoryKind.result,
      examId: selected.exam.id,
      examName: selected.exam.title,
      title: sources.publication?.title ?? 'Official result publication',
      url: uri,
      viewedAtUtc: DateTime.now().toUtc(),
      publishedAtUtc: sources.publication?.publishedAtUtc,
      sittingLabel: selected.details,
    );
    await openSource(
      context,
      uri,
      onOpened: () =>
          unawaited(_history.record(entry).catchError((Object _) {})),
    );
  }

  Future<void> _refresh() async {
    if (_selected == null) return;
    final generation = ++_generation;
    final selection = _selected!.selection;
    setState(() {
      _loading = true;
      _failed = false;
    });
    bool current() => mounted && generation == _generation;
    try {
      final (publications, version, monitorStatus, sittings) = await (
        widget.repository.loadPublications(selection).then((items) {
          if (current() && items.isNotEmpty) {
            setState(() => _publications = items);
          }
          return items;
        }),
        widget.repository.loadResultVersion(selection).then((value) {
          if (current() &&
              value != null &&
              value.state != PublicationState.notReleased) {
            setState(() => _version = value);
          }
          return value;
        }),
        widget.repository.loadResultMonitorStatus(),
        widget.repository.loadSittings(selection.examId),
      ).wait;
      if (current()) {
        final sitting = sittings
            .where(
              (s) =>
                  s.id == selection.sittingId &&
                  s.examId == selection.examId &&
                  s.categories.containsKey(selection.categoryId),
            )
            .firstOrNull;
        if (sitting == null) {
          throw const FormatException(
            'Selected sitting is no longer available.',
          );
        }
        _selected = SelectedExam(
          _selected!.exam,
          sitting,
          selection.categoryId,
        );
        _publications = publications;
        _version = version;
        _monitorStatus = monitorStatus;
        _hasResultsSnapshot = true;
        unawaited(
          _inbox
              .observe(
                selection: selection,
                sitting: sitting,
                publications: publications,
              )
              .catchError((Object _) {}),
        );
      }
    } catch (_) {
      if (current()) _failed = true;
    } finally {
      if (current()) setState(() => _loading = false);
    }
  }

  Future<void> _refreshAlerts(ExamSelection selection) async {
    if (!mounted || _selected?.selection != selection) return;
    await _refresh();
    if (!mounted || _selected?.selection != selection) return;
    final selected = _selected!;
    try {
      final feed = await widget.repository.loadAdvisories(selection.examId);
      if (!mounted || _selected?.selection != selection) return;
      if (feed != null) {
        await _inbox.observe(
          selection: selection,
          sitting: selected.sitting,
          publications: _publications,
          feed: feed,
        );
      }
    } catch (_) {
      // Existing alerts stay visible when one official source is unavailable.
    }
  }

  Future<void> _change() async {
    final selected = await Navigator.push<SelectedExam>(
      context,
      MaterialPageRoute(
        builder: (context) => Scaffold(
          appBar: AppBar(
            leading: const DesignBackButton(),
            toolbarHeight: math.max(
              56,
              MediaQuery.textScalerOf(context).scale(28) + 16,
            ),
            title: const Text('Exam selection'),
          ),
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(screenGutter),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: maxContentWidth),
                  child: ExamSelectionScreen(
                    repository: widget.repository,
                    current: _selected,
                    onSelected: (selected) => Navigator.pop(context, selected),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    if (selected != null && mounted) await _select(selected);
  }

  Widget _content() {
    if (_inSettings) {
      return SettingsScreen(
        store: _store,
        lists: _lists,
        bookmarks: _bookmarks,
        history: _history,
        alerts: _inbox,
        push: _push,
        selection: _selected?.selection,
        examTitle: _selected?.exam.title,
        examDetails: _selected?.details,
        restoringPush: _restoringPush,
        pushAlertsKey: _pushAlertsTile,
        onChange: _change,
        onLocalDeleted: () {
          setState(() {
            _selected = null;
            _version = null;
            _monitorStatus = null;
            _hasResultsSnapshot = false;
            _publications = [];
            _generation++;
            _restoringSelection = false;
            _selectionToRetry = null;
            _loading = false;
            _failed = false;
            _localError = null;
          });
        },
      );
    }
    if (_inBookmarks) {
      return BookmarksScreen(library: _bookmarks, historyLibrary: _history);
    }
    if (_inHistory) return HistoryScreen(library: _history);
    if (_restoringSelection) {
      return const Notice(
        'Loading official information',
        'Restoring your exam selection.',
        action: KikoProgressBar(label: 'Restoring your exam selection'),
      );
    }
    if (_selected == null) return const SizedBox.shrink();
    if (_inUpdates) {
      return UpdatesScreen(
        repository: widget.repository,
        selection: _selected!.selection,
        examId: _selected!.exam.id,
        examTitle: _selected!.exam.title,
        bookmarks: _bookmarks,
        historyLibrary: _history,
        onFeedLoaded: _observeUpdates,
        revision: _advisoryRevision,
      );
    }
    final hasPrevious = _hasResultsInformation;
    return ResultsScreen(
      version: _version,
      publications: _publications,
      bookmarks: _bookmarks,
      historyLibrary: _history,
      examId: _selected!.exam.id,
      examName: _selected!.exam.title,
      sittingLabel: _selected!.details,
      sitting: _selected!.sitting,
      monitorStatus: _monitorStatus,
      loading: _loading && !hasPrevious,
      failed: _failed && !hasPrevious,
      onRetry: _failed && !hasPrevious ? _refresh : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final showingWelcome =
        _showWelcome || (_readingLaunch && !widget.openedFromHistory);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        if (_readingLaunch && !showingWelcome)
          ColoredBox(color: Theme.of(context).scaffoldBackgroundColor),
        if (!_readingLaunch)
          ExcludeSemantics(
            excluding: showingWelcome,
            child: ExcludeFocus(
              excluding: showingWelcome,
              child: IgnorePointer(
                ignoring: showingWelcome,
                child: TickerMode(
                  enabled: !showingWelcome,
                  child: _buildShell(context),
                ),
              ),
            ),
          ),
        IgnorePointer(
          ignoring: !showingWelcome,
          child: AnimatedSwitcher(
            duration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 400),
            reverseDuration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 200),
            child: showingWelcome
                ? WelcomeScreen(
                    key: const ValueKey('welcome'),
                    advisoryPilot: widget.advisoryPilot,
                    onGetStarted: _finishIntro,
                    showGetStarted: !_readingLaunch && !_introSeen,
                    showOpening: !_readingLaunch || _showLaunchProgress,
                    busy: _savingIntro,
                    error: _introError,
                  )
                : const SizedBox.shrink(key: ValueKey('welcome-dismissed')),
          ),
        ),
      ],
    );
  }

  Widget _buildShell(BuildContext context) {
    _scheduleResultCelebration();
    return ExamShell(
      advisoryPilot: widget.advisoryPilot,
      destination: _destination,
      onNavigate: (index) => setState(() {
        _previousDestination = _destination;
        _destination = index;
      }),
      onBack: () => setState(() => _destination = _previousDestination),
      examTitle: _selected?.exam.title,
      examDetails: _selected?.details,
      onAlerts: () => unawaited(_openAlertsFromBell()),
      unreadAlerts: _inbox.unread(_selected?.selection),
      restoringSelection: _restoringSelection,
      onChoose: _change,
      canRefresh:
          _selected != null && !_inSettings && !_inBookmarks && !_inHistory,
      onRefresh: _inUpdates
          ? () => setState(() => _advisoryRevision++)
          : _inBookmarks || _inHistory || _loading
          ? null
          : _refresh,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_inbox.unread(_selected?.selection) > 0 && !_inSettings)
            Notice(
              'New exam alerts',
              '${_inbox.unread(_selected?.selection)} unread alerts for your selected exam.',
              glyph: DesignGlyph.pushAlerts,
              action: OutlinedButton(
                onPressed: () => unawaited(_showAlerts()),
                child: const Text('View alerts'),
              ),
            ),
          if (_launchReadFailed)
            Notice(
              'Device preferences',
              'Saved preferences could not be restored.',
              warning: true,
              action: OutlinedButton(
                onPressed: _retryLaunch,
                child: const Text('Retry'),
              ),
            ),
          if (_selectionToRetry case final selection?)
            Notice(
              'Saved exam selection unavailable',
              'The official catalog could not be reached to restore your saved selection.',
              glyph: DesignGlyph.unreachable,
              action: OutlinedButton(
                onPressed: () => _restoreSelection(selection),
                child: const Text('Retry'),
              ),
            ),
          if (_localError != null && _inSettings)
            Notice('Device preferences', _localError!),
          if (_destination == 0 && _failed && _hasResultsInformation)
            const Notice(
              "Couldn't refresh",
              'Showing previously retrieved information.',
              warning: true,
            ),
          if (_destination == 0 && _loading && _hasResultsInformation)
            const LinearProgressIndicator(),
          KeyedSubtree(key: ValueKey(_destination), child: _content()),
        ],
      ),
    );
  }
}
