import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../storage/private_store.dart';
import 'design.dart';
import 'motion_samples.dart';

double motionSample(List<List<double>> points, double t) {
  if (t <= points.first[0]) return points.first[1];
  for (var i = 1; i < points.length; i++) {
    final a = points[i - 1], b = points[i];
    if (t <= b[0]) return a[1] + (b[1] - a[1]) * (t - a[0]) / (b[0] - a[0]);
  }
  return points.last[1];
}

/// Shared actions stay available in pushed source and alert routes too.
class AppActions extends NavigatorObserver {
  VoidCallback? openBookmarks;
  VoidCallback? routeChanged;
  Route<dynamic>? top;
  bool get atHome => top?.isFirst ?? true;
  void _changed(Route<dynamic>? route) {
    top = route;
    scheduleMicrotask(() => routeChanged?.call());
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _changed(route);
  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _changed(previousRoute);
  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (top == route) _changed(previousRoute);
  }
}

class AppActionsScope extends InheritedWidget {
  const AppActionsScope({
    required this.actions,
    required super.child,
    super.key,
  });
  final AppActions actions;
  static AppActions? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppActionsScope>()?.actions;
  @override
  bool updateShouldNotify(AppActionsScope oldWidget) =>
      actions != oldWidget.actions;
}

class AppearanceScope extends InheritedWidget {
  const AppearanceScope({
    required this.mode,
    required this.change,
    required this.busy,
    required super.child,
    super.key,
  });
  final ThemeMode mode;
  final bool busy;
  final Future<void> Function(ThemeMode, Offset, bool) change;
  static AppearanceScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppearanceScope>();
  @override
  bool updateShouldNotify(AppearanceScope oldWidget) =>
      mode != oldWidget.mode || busy != oldWidget.busy;
}

class AppAppearance extends StatefulWidget {
  const AppAppearance({required this.home, super.key});
  final Widget home;
  @override
  State<AppAppearance> createState() => _AppAppearanceState();
}

class _AppAppearanceState extends State<AppAppearance>
    with SingleTickerProviderStateMixin {
  final _store = PrivateStore();
  final _capture = GlobalKey();
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  final _actions = AppActions();
  late final _reveal = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );
  ThemeMode _mode = ThemeMode.system;
  ui.Image? _oldFrame;
  Offset _origin = Offset.zero;
  bool _busy = false, _changedManually = false;
  @override
  void initState() {
    super.initState();
    unawaited(_restore());
  }

  Future<void> _restore() async {
    try {
      final saved = await _store.readThemeMode();
      if (mounted && !_changedManually && saved != null) {
        setState(() => _mode = ThemeMode.values.byName(saved));
      }
    } catch (_) {
      /* System appearance remains available if storage is unavailable. */
    }
  }

  Future<void> _change(ThemeMode next, Offset origin, bool reduced) async {
    if (_busy || next == _mode) return;
    _changedManually = true;
    setState(() => _busy = true);
    ui.Image? snapshot;
    try {
      await _store.saveThemeMode(next.name);
      if (!mounted) return;
      if (!reduced) {
        final boundary =
            _capture.currentContext?.findRenderObject()
                as RenderRepaintBoundary?;
        if (boundary != null && !boundary.debugNeedsPaint) {
          try {
            snapshot = await boundary.toImage(pixelRatio: 1.5);
          } catch (_) {
            // Some native surfaces cannot be captured; the theme still changes.
          }
        }
      }
      if (!mounted) {
        snapshot?.dispose();
        return;
      }
      _reveal.value = 0;
      setState(() {
        _origin = origin;
        _oldFrame = snapshot;
        _mode = next;
      });
      if (snapshot != null) {
        await WidgetsBinding.instance.endOfFrame;
        if (mounted) await _reveal.forward(from: 0).orCancel;
      }
    } on TickerCanceled {
      // The app was disposed during the reveal.
    } catch (_) {
      _messenger.currentState?.showSnackBar(
        const SnackBar(
          content: Text('Appearance could not be saved. Try again.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _oldFrame = null;
          _busy = false;
        });
        snapshot?.dispose();
      }
    }
  }

  @override
  void dispose() {
    _actions.openBookmarks = null;
    _actions.routeChanged = null;
    _reveal.dispose();
    _oldFrame?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.topLeft,
    fit: StackFit.expand,
    children: [
      RepaintBoundary(
        key: _capture,
        child: MaterialApp(
          title: 'ResView',
          debugShowCheckedModeBanner: false,
          scaffoldMessengerKey: _messenger,
          theme: appTheme(Brightness.light),
          darkTheme: appTheme(Brightness.dark),
          themeMode: _mode,
          themeAnimationDuration: Duration.zero,
          navigatorObservers: [_actions],
          builder: (context, child) => AppActionsScope(
            actions: _actions,
            child: AppearanceScope(
              mode: _mode,
              change: _change,
              busy: _busy,
              child: child!,
            ),
          ),
          home: widget.home,
        ),
      ),
      if (_oldFrame case final frame?)
        IgnorePointer(
          child: ExcludeSemantics(
            child: CustomPaint(
              painter: _ThemeRevealPainter(frame, _origin, _reveal),
            ),
          ),
        ),
    ],
  );
}

class _ThemeRevealPainter extends CustomPainter {
  _ThemeRevealPainter(this.frame, this.origin, this.animation)
    : super(repaint: animation);
  final ui.Image frame;
  final Offset origin;
  final Animation<double> animation;
  @override
  void paint(Canvas canvas, Size size) {
    final farthest = [
      Offset.zero,
      Offset(size.width, 0),
      Offset(0, size.height),
      Offset(size.width, size.height),
    ].map((p) => (p - origin).distance).reduce(math.max);
    final radius = farthest * motionSample(themeReveal, animation.value);
    final path = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addOval(Rect.fromCircle(center: origin, radius: radius));
    canvas.save();
    canvas.clipPath(path);
    canvas.drawImageRect(
      frame,
      Rect.fromLTWH(0, 0, frame.width.toDouble(), frame.height.toDouble()),
      Offset.zero & size,
      Paint(),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ThemeRevealPainter oldDelegate) =>
      frame != oldDelegate.frame || origin != oldDelegate.origin;
}

class ThemeToggleButton extends StatelessWidget {
  const ThemeToggleButton({super.key});
  @override
  Widget build(BuildContext context) {
    final appearance = AppearanceScope.maybeOf(context);
    if (appearance == null) return const SizedBox.shrink();
    final dark = Theme.of(context).brightness == Brightness.dark;
    return IconButton(
      color: Colors.white,
      tooltip: dark ? 'Switch to light theme' : 'Switch to dark theme',
      onPressed: appearance.busy
          ? null
          : () {
              final box = context.findRenderObject() as RenderBox;
              unawaited(
                appearance.change(
                  dark ? ThemeMode.light : ThemeMode.dark,
                  box.localToGlobal(box.size.center(Offset.zero)),
                  MediaQuery.disableAnimationsOf(context),
                ),
              );
            },
      icon: CustomPaint(
        size: const Size.square(24),
        painter: _ThemeIconPainter(dark),
      ),
    );
  }
}

class AppearancePreference extends StatelessWidget {
  const AppearancePreference({super.key});
  @override
  Widget build(BuildContext context) {
    final appearance = AppearanceScope.maybeOf(context);
    if (appearance == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 24, bottom: 8),
          child: Text('Appearance'),
        ),
        DropdownButtonFormField<ThemeMode>(
          key: ValueKey(appearance.mode),
          initialValue: appearance.mode,
          decoration: const InputDecoration(labelText: 'Theme'),
          items: const [
            DropdownMenuItem(value: ThemeMode.system, child: Text('System')),
            DropdownMenuItem(value: ThemeMode.light, child: Text('Light')),
            DropdownMenuItem(value: ThemeMode.dark, child: Text('Dark')),
          ],
          onChanged: appearance.busy
              ? null
              : (mode) {
                  if (mode == null) return;
                  final box = context.findRenderObject() as RenderBox;
                  unawaited(
                    appearance.change(
                      mode,
                      box.localToGlobal(box.size.center(Offset.zero)),
                      MediaQuery.disableAnimationsOf(context),
                    ),
                  );
                },
        ),
      ],
    );
  }
}

class _ThemeIconPainter extends CustomPainter {
  const _ThemeIconPainter(this.sun);
  final bool sun;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    if (sun) {
      canvas.drawCircle(const Offset(12, 12), 4, paint);
      for (var i = 0; i < 8; i++) {
        final angle = i * math.pi / 4;
        final unit = Offset(math.cos(angle), math.sin(angle));
        canvas.drawLine(
          const Offset(12, 12) + unit * 7,
          const Offset(12, 12) + unit * 9.5,
          paint,
        );
      }
    } else {
      canvas.drawPath(
        Path()
          ..moveTo(20, 14.5)
          ..cubicTo(16, 16, 10, 12.5, 10, 7)
          ..cubicTo(10, 5.5, 10.3, 4.4, 11, 3)
          ..cubicTo(4, 3.8, 1.8, 12.8, 6.8, 18)
          ..cubicTo(11.1, 22.5, 18.8, 20.5, 20, 14.5)
          ..close(),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_ThemeIconPainter oldDelegate) => sun != oldDelegate.sun;
}
