import 'package:flutter/material.dart';

import 'design.dart';

/// A visible, accessible escape route shared by every Kiko feedback popup.
class KikoDialogTitle extends StatelessWidget {
  const KikoDialogTitle(this.title, {super.key});
  final String title;
  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Padding(
        padding: const EdgeInsets.only(top: 44),
        child: SizedBox(
          width: double.infinity,
          child: Text(title, textAlign: TextAlign.center),
        ),
      ),
      Positioned(
        top: 0,
        right: 0,
        child: IconButton(
          tooltip: 'Close',
          onPressed: () => Navigator.of(context).pop(),
          icon: const DesignIcon(DesignGlyph.close, size: 16),
        ),
      ),
    ],
  );
}
