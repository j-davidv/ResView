import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'appearance.dart';
import 'motion_samples.dart';
import 'kiko_dialog.dart';

/// Two applause frames and two right-facing flight frames share one texture.
class KikoPose extends StatelessWidget {
  const KikoPose({required this.frame, this.size = 160, super.key});
  final int frame;
  final double size;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ClipRect(
      child: SizedBox.square(
        dimension: size,
        child: OverflowBox(
          alignment: Alignment.topLeft,
          minWidth: size * 2,
          maxWidth: size * 2,
          minHeight: size * 2,
          maxHeight: size * 2,
          child: Transform.translate(
            offset: Offset(-(frame % 2) * size, -(frame ~/ 2) * size),
            child: Image.asset(
              'assets/mascot/kiko-motion.png',
              width: size * 2,
              height: size * 2,
              fit: BoxFit.fill,
              filterQuality: FilterQuality.medium,
            ),
          ),
        ),
      ),
    ),
  );
}

class KikoProgressBar extends StatefulWidget {
  const KikoProgressBar({required this.label, super.key});
  final String label;
  @override
  State<KikoProgressBar> createState() => _KikoProgressBarState();
}

class _KikoProgressBarState extends State<KikoProgressBar>
    with SingleTickerProviderStateMixin {
  late final _flight = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );
  bool _reduced = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.disableAnimationsOf(context);
    if (_reduced) {
      _flight.stop();
    } else if (!_flight.isAnimating) {
      _flight.repeat();
    }
  }

  @override
  void dispose() {
    _flight.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: widget.label,
    liveRegion: true,
    child: ExcludeSemantics(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LayoutBuilder(
              builder: (context, constraints) => SizedBox(
                height: 82,
                child: ClipRect(
                  child: AnimatedBuilder(
                    animation: _flight,
                    builder: (context, _) {
                      final t = _reduced ? .5 : _flight.value;
                      return Align(
                        alignment: Alignment.topLeft,
                        child: Transform.translate(
                          offset: Offset(
                            (constraints.maxWidth - 80) * t,
                            _reduced ? 0 : math.sin(t * math.pi * 4) * 3,
                          ),
                          child: KikoPose(
                            frame: _reduced
                                ? 2
                                : 2 + ((t * 2600 / 180).floor() % 2),
                            size: 80,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
            LinearProgressIndicator(value: _reduced ? .5 : null),
            const SizedBox(height: 8),
            Text(
              '${widget.label}…',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    ),
  );
}

/// Uses real icon positions so the indicator also follows wrapped navigation.
class GooeyNavigation extends StatefulWidget {
  const GooeyNavigation({
    required this.index,
    required this.count,
    required this.builder,
    super.key,
  });
  final int index, count;
  final Widget Function(List<GlobalKey>) builder;
  @override
  State<GooeyNavigation> createState() => _GooeyNavigationState();
}

class _GooeyNavigationState extends State<GooeyNavigation>
    with SingleTickerProviderStateMixin {
  late List<GlobalKey> _icons = List.generate(widget.count, (_) => GlobalKey());
  final _surface = GlobalKey();
  late final _move = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1133),
    value: 1,
  );
  Offset? _current, _from;
  bool _reduced = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.disableAnimationsOf(context);
    if (_reduced) _move.value = 1;
  }

  @override
  void didUpdateWidget(GooeyNavigation oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.count != oldWidget.count) {
      _icons = List.generate(widget.count, (_) => GlobalKey());
    }
    if (widget.index != oldWidget.index) {
      _from = _current;
      if (_reduced) {
        _move.value = 1;
      } else {
        _move.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _move.dispose();
    super.dispose();
  }

  Offset? _target() {
    final icon =
        _icons[widget.index].currentContext?.findRenderObject() as RenderBox?;
    final surface = _surface.currentContext?.findRenderObject() as RenderBox?;
    if (icon == null || surface == null || !icon.hasSize || !surface.hasSize) {
      return null;
    }
    return icon.localToGlobal(icon.size.center(Offset.zero), ancestor: surface);
  }

  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surface,
    child: CustomPaint(
      key: _surface,
      painter: _GooPainter(
        animation: _move,
        color: Theme.of(context).colorScheme.primaryContainer,
        target: _target,
        from: _from,
        current: (point) => _current = point,
      ),
      child: widget.builder(_icons),
    ),
  );
}

class _GooPainter extends CustomPainter {
  _GooPainter({
    required this.animation,
    required this.color,
    required this.target,
    required this.from,
    required this.current,
  }) : super(repaint: animation);
  final Animation<double> animation;
  final Color color;
  final Offset? Function() target;
  final Offset? from;
  final void Function(Offset) current;
  @override
  void paint(Canvas canvas, Size size) {
    final end = target();
    if (end == null) return;
    final t = animation.value;
    final center = Offset.lerp(from ?? end, end, motionSample(tabPosition, t))!;
    current(center);
    final width =
        math.min(64.0, size.width / 4 - 8) * motionSample(tabWidth, t);
    final height = 32 * motionSample(tabHeight, t);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: center, width: width, height: height),
        Radius.circular(height / 2),
      ),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_GooPainter oldDelegate) => true;
}

Future<bool?> showKikoCelebration(
  BuildContext context, {
  required bool results,
}) => showDialog<bool>(
  context: context,
  builder: (_) => KikoCelebration(results: results),
);

class KikoCelebration extends StatefulWidget {
  const KikoCelebration({
    required this.results,
    this.title,
    this.message,
    this.actions,
    super.key,
  });
  final bool results;
  final String? title, message;
  final List<Widget>? actions;
  @override
  State<KikoCelebration> createState() => _KikoCelebrationState();
}

class _KikoCelebrationState extends State<KikoCelebration>
    with SingleTickerProviderStateMixin {
  late final _burst = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 5700),
  );
  _BurstScene? _scene;
  bool _reduced = false;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final scene = await _BurstScene.load();
      if (!mounted) return;
      setState(() => _scene = scene);
      if (!_reduced) _burst.forward(from: 0);
    } catch (_) {
      /* Kiko and the confirmed success message still appear. */
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.disableAnimationsOf(context);
    if (_reduced) {
      _burst.stop();
    } else if (_scene != null && _burst.value < 1) {
      _burst.forward();
    }
  }

  @override
  void dispose() {
    _burst.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    titlePadding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
    title: KikoDialogTitle(
      widget.title ??
          (widget.results ? 'The results are here!' : 'Saved to bookmarks!'),
    ),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 210,
          width: 280,
          child: AnimatedBuilder(
            animation: _burst,
            builder: (context, _) => CustomPaint(
              foregroundPainter: _reduced || _scene == null
                  ? null
                  : _BurstPainter(_scene!, 1300 + _burst.value * 5700),
              child: Center(
                child: Semantics(
                  label: 'Kiko is applauding',
                  image: true,
                  child: KikoPose(
                    frame: _reduced || _burst.isCompleted
                        ? 0
                        : ((_burst.value * 5700 / 240).floor() % 2),
                    size: 180,
                  ),
                ),
              ),
            ),
          ),
        ),
        Text(
          widget.message ??
              (widget.results
                  ? 'A new official result is available for your selected exam.'
                  : 'Your source is saved on this phone. Kiko is cheering you on!'),
          textAlign: TextAlign.center,
        ),
      ],
    ),
    actionsAlignment: MainAxisAlignment.center,
    actionsOverflowAlignment: OverflowBarAlignment.center,
    actionsOverflowButtonSpacing: 8,
    actions:
        widget.actions ??
        [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Done'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              widget.results ? 'View results' : 'View bookmarks',
              textAlign: TextAlign.center,
            ),
          ),
        ],
  );
}

class _BurstScene {
  _BurstScene(this.nodes, this.images);
  final List<dynamic> nodes;
  final Map<String, ui.Image> images;
  static Future<_BurstScene>? _cached;
  static Future<_BurstScene> load() => _cached ??= _load();
  static Future<_BurstScene> _load() async {
    final data = jsonDecode(
      await rootBundle.loadString('assets/motion/confetti.json'),
    ) as Map;
    final nodes = data['nodes'] as List;
    final names = nodes.map((n) => n['a']).whereType<String>().toSet();
    final images = <String, ui.Image>{};
    for (final name in names) {
      final bytes = await rootBundle.load('assets/motion/$name.png');
      final codec = await ui.instantiateImageCodec(
        bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
      );
      images[name] = (await codec.getNextFrame()).image;
      codec.dispose();
    }
    return _BurstScene(nodes, images);
  }
}

double _track(Map tracks, String field, double time, double fallback) {
  final frames = tracks[field] as List?;
  if (frames == null || frames.isEmpty) return fallback;
  if (time <= (frames.first[0] as num)) {
    return (frames.first[1] as num).toDouble();
  }
  for (var i = 1; i < frames.length; i++) {
    final a = frames[i - 1] as List, b = frames[i] as List;
    if (time <= (b[0] as num)) {
      var t = (time - (a[0] as num)) / ((b[0] as num) - (a[0] as num));
      if (a.length > 2 && a[2] == 'hold') t = 0;
      if (a.length > 2 && a[2] is List) {
        final e = (a[2] as List).cast<num>();
        t = Cubic(
          e[0].toDouble(),
          e[1].toDouble(),
          e[2].toDouble(),
          e[3].toDouble(),
        ).transform(t.clamp(0, 1));
      }
      return (a[1] as num).toDouble() + ((b[1] as num) - (a[1] as num)) * t;
    }
  }
  return (frames.last[1] as num).toDouble();
}

class _BurstPainter extends CustomPainter {
  _BurstPainter(this.scene, this.time);
  final _BurstScene scene;
  final double time;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    // Retain the original 1080-wide scene, centered on applauding Kiko.
    final scale = size.width / 1080;
    canvas.translate(size.width / 2, size.height * .48);
    canvas.scale(scale);
    for (final raw in scene.nodes) {
      final n = raw as Map, tracks = n['tracks'] as Map;
      final alpha = _track(tracks, 'alpha', time, 1).clamp(0.0, 1.0);
      if (alpha <= .001) continue;
      final w = (n['w'] as num).toDouble(), h = (n['h'] as num).toDouble();
      canvas.save();
      canvas.translate(
        (n['x'] as num) + w / 2 - 540 + _track(tracks, 'x', time, 0),
        (n['y'] as num) + h / 2 - 860 + _track(tracks, 'y', time, 0),
      );
      canvas.rotate(_track(tracks, 'rotation', time, 0));
      final s = _track(tracks, 'scale', time, 1);
      canvas.scale(s, s * _track(tracks, 'scaleY', time, 1));
      final rect = Rect.fromCenter(center: Offset.zero, width: w, height: h);
      final sprite = scene.images[n['a']];
      if (sprite != null) {
        canvas.drawImageRect(
          sprite,
          Rect.fromLTWH(
            0,
            0,
            sprite.width.toDouble(),
            sprite.height.toDouble(),
          ),
          rect,
          Paint()
            ..color = Colors.white.withValues(alpha: alpha)
            ..filterQuality = FilterQuality.low,
        );
      } else {
        final hex = (n['c'] as String? ?? '#ededed').replaceFirst('#', '');
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, const Radius.circular(2)),
          Paint()
            ..color = Color(int.parse('ff$hex', radix: 16))
                .withValues(alpha: alpha),
        );
      }
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BurstPainter oldDelegate) =>
      time != oldDelegate.time || scene != oldDelegate.scene;
}
