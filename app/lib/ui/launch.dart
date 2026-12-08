import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'design.dart';
import 'kiko.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({
    required this.onGetStarted,
    this.showGetStarted = true,
    this.showOpening = true,
    this.advisoryPilot = true,
    this.busy = false,
    this.error,
    super.key,
  });

  final VoidCallback onGetStarted;
  final bool showGetStarted, showOpening, advisoryPilot, busy;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final canvas = theme.scaffoldBackgroundColor;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: designSystemBars(canvas, canvas),
      child: Scaffold(
        backgroundColor: canvas,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, viewport) {
              final heroHeight = (viewport.maxHeight * .34).clamp(150.0, 264.0);
              final mascotSize = (heroHeight - 12).clamp(138.0, 252.0);
              return Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Column(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(28, 18, 28, 26),
                          child: Column(
                            children: [
                              Text(
                                'ResView',
                                textAlign: TextAlign.center,
                                style: designType(20, 28, FontWeight.w700)
                                    .copyWith(
                                      color: colors.primary,
                                      letterSpacing: -.6,
                                    ),
                              ),
                              const SizedBox(height: 12),
                              SizedBox(
                                height: heroHeight,
                                width: double.infinity,
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    Container(
                                      width: mascotSize * .89,
                                      height: mascotSize * .89,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        gradient: RadialGradient(
                                          colors: [
                                            dark
                                                ? const Color(0xff253b25)
                                                : const Color(0xffe9f1d8),
                                            canvas,
                                          ],
                                          stops: const [.65, 1],
                                        ),
                                      ),
                                    ),
                                    Transform.translate(
                                      offset: const Offset(8, 3),
                                      child: Container(
                                        width: mascotSize * .89,
                                        height: mascotSize * .89,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: colors.primary.withValues(
                                              alpha: .10,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    KikoMascot(size: mascotSize),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Say hello to Kiko',
                                style: designType(13, 20, FontWeight.w600)
                                    .copyWith(
                                      color: colors.primary,
                                      letterSpacing: .2,
                                    ),
                              ),
                              const SizedBox(height: 10),
                              Semantics(
                                header: true,
                                child: Text.rich(
                                  TextSpan(
                                    children: [
                                      const TextSpan(text: 'Welcome to\n'),
                                      TextSpan(
                                        text: 'ResView.',
                                        style: TextStyle(color: colors.primary),
                                      ),
                                    ],
                                  ),
                                  textAlign: TextAlign.center,
                                  style: designType(
                                    36,
                                    41,
                                    FontWeight.w700,
                                  ).copyWith(letterSpacing: -1.35),
                                ),
                              ),
                              const SizedBox(height: 17),
                              Text(
                                'Your exam, one step at a time.\nFollow official PRC results\n'
                                '${advisoryPilot ? 'and exam updates' : 'and announcements'} in one place.',
                                textAlign: TextAlign.center,
                                style: designType(
                                  14,
                                  23,
                                  FontWeight.w400,
                                ).copyWith(color: colors.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(28, 12, 28, 16),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (error != null) ...[
                              Semantics(
                                liveRegion: true,
                                child: Text(
                                  error!,
                                  style: TextStyle(color: colors.error),
                                ),
                              ),
                              const SizedBox(height: 12),
                            ],
                            SizedBox(
                              width: double.infinity,
                              height: showGetStarted ? null : 54,
                              child: showGetStarted
                                  ? FilledButton(
                                      onPressed: busy ? null : onGetStarted,
                                      style: FilledButton.styleFrom(
                                        minimumSize: const Size(48, 54),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                        ),
                                      ),
                                      child: const Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Flexible(child: Text('Get started')),
                                          SizedBox(width: 14),
                                          DesignIcon(
                                            DesignGlyph.next,
                                            size: 20,
                                          ),
                                        ],
                                      ),
                                    )
                                  : showOpening
                                  ? Center(
                                      child: Semantics(
                                        liveRegion: true,
                                        child: Text(
                                          'Opening ResView…',
                                          style: theme.textTheme.titleSmall
                                              ?.copyWith(color: colors.primary),
                                        ),
                                      ),
                                    )
                                  : const SizedBox.shrink(),
                            ),
                            const SizedBox(height: 14),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                DesignIcon(
                                  DesignGlyph.privacy,
                                  size: 14,
                                  color: colors.onSurfaceVariant,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    'No account needed.',
                                    textAlign: TextAlign.center,
                                    style: designType(
                                      12,
                                      19,
                                      FontWeight.w400,
                                    ).copyWith(color: colors.onSurfaceVariant),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 13),
                            Text(
                              'Independent app. Not affiliated with PRC.',
                              textAlign: TextAlign.center,
                              style: designType(
                                12,
                                18,
                                FontWeight.w400,
                              ).copyWith(color: colors.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
