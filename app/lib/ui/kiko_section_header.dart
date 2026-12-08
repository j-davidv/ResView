import 'package:flutter/material.dart';

import 'design.dart';

enum KikoSection {
  results('Results', DesignGlyph.results),
  updates('Updates', DesignGlyph.updates),
  bookmarks('Bookmarks', DesignGlyph.bookmark),
  history('History', DesignGlyph.history),
  settings('Settings', DesignGlyph.settings),
  alerts('Alerts', DesignGlyph.pushAlerts);

  const KikoSection(this.title, this.glyph);
  final String title;
  final DesignGlyph glyph;

  String get artwork => 'assets/mascot/sections/$name.png';
}

class KikoSectionHeader extends StatelessWidget {
  const KikoSectionHeader(this.section, {this.style, super.key});

  final KikoSection section;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(child: Text(section.title, style: style)),
        const SizedBox(width: 6),
        Image.asset(
          section.artwork,
          width: 76,
          height: 60,
          fit: BoxFit.contain,
          alignment: AlignmentDirectional.centerStart,
          excludeFromSemantics: true,
        ),
      ],
    ),
  );
}
