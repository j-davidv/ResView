import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The approved artwork, animated as overlapping 2D body and wing cutouts.
class KikoMascot extends StatefulWidget {
  const KikoMascot({this.size = 252, super.key});
  final double size;

  @override
  State<KikoMascot> createState() => _KikoMascotState();
}

class _KikoMascotState extends State<KikoMascot> with TickerProviderStateMixin {
  late final _idle = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 5),
  );
  late final _greeting = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  );
  bool _reduceMotion = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (_reduceMotion) {
      _idle.stop();
      _greeting.stop();
    } else if (!_idle.isAnimating) {
      _idle.repeat();
    }
  }

  @override
  void dispose() {
    _idle.dispose();
    _greeting.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Say hello to Kiko',
    button: true,
    child: TextButton(
      onPressed: () {
        if (!_reduceMotion) _greeting.forward(from: 0);
      },
      style: TextButton.styleFrom(
        padding: EdgeInsets.zero,
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: const CircleBorder(),
      ),
      child: ExcludeSemantics(
        child: SizedBox.square(
          dimension: widget.size,
          child: RepaintBoundary(
            child: AnimatedBuilder(
              animation: Listenable.merge([_idle, _greeting]),
              builder: (context, child) {
                final phase = _reduceMotion ? 0.0 : _idle.value;
                final hello = _reduceMotion ? 0.0 : _greeting.value;
                final bob = math.sin(phase * math.pi * 2);
                final wave = phase > .48
                    ? 0.0
                    : math.sin(phase / .48 * math.pi * 3) * -.14;
                final greeting = math.sin(hello * math.pi * 6) * .17;
                return Transform.translate(
                  offset: Offset(0, -bob * 3 - math.sin(hello * math.pi) * 4),
                  child: Transform.rotate(
                    angle: bob * .015,
                    alignment: const Alignment(0, .76),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Positioned(
                          left: widget.size * .65,
                          top: widget.size * .68,
                          width: widget.size * .08,
                          height: widget.size * .10,
                          child: const DecoratedBox(
                            decoration: BoxDecoration(
                              color: Color(0xff72aa08),
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                        child!,
                        Transform.rotate(
                          angle: wave + greeting,
                          alignment: const Alignment(.34, .38),
                          child: ClipPath(
                            clipper: const _WingClipper(),
                            child: _artwork(),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
              child: ClipPath(clipper: const _BodyClipper(), child: _artwork()),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _artwork() => Image.asset(
    'assets/mascot/kiko.png',
    fit: BoxFit.contain,
    filterQuality: FilterQuality.medium,
    excludeFromSemantics: true,
    gaplessPlayback: true,
  );
}

Path _wingPath(Size size) => Path()
  ..moveTo(size.width * .66, size.height * .685)
  ..lineTo(size.width * .73, size.height * .61)
  ..lineTo(size.width * .82, size.height * .55)
  ..lineTo(size.width * .90, size.height * .55)
  ..lineTo(size.width * .90, size.height * .80)
  ..lineTo(size.width * .70, size.height * .80)
  ..lineTo(size.width * .70, size.height * .76)
  ..close();

class _WingClipper extends CustomClipper<Path> {
  const _WingClipper();
  @override
  Path getClip(Size size) => _wingPath(size);
  @override
  bool shouldReclip(_WingClipper oldClipper) => false;
}

class _BodyClipper extends CustomClipper<Path> {
  const _BodyClipper();
  @override
  Path getClip(Size size) => Path.combine(
    PathOperation.difference,
    Path()..addRect(Offset.zero & size),
    _wingPath(size),
  );
  @override
  bool shouldReclip(_BodyClipper oldClipper) => false;
}
