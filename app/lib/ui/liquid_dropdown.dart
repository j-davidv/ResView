import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'design.dart';

/// EmberReady's rounded, inline dropdown and spring expansion in ResView colors.
class LiquidDropdown<T> extends StatefulWidget {
  const LiquidDropdown({
    required this.prompt,
    required this.values,
    required this.label,
    required this.expanded,
    required this.onToggle,
    required this.onChanged,
    this.value,
    this.selectedValueColor,
    this.searchable = false,
    this.enabled = true,
    super.key,
  });
  final String prompt;
  final List<T> values;
  final String Function(T) label;
  final T? value;
  final Color? selectedValueColor;
  final bool expanded, searchable, enabled;
  final VoidCallback onToggle;
  final ValueChanged<T> onChanged;
  @override
  State<LiquidDropdown<T>> createState() => _LiquidDropdownState<T>();
}

class _LiquidDropdownState<T> extends State<LiquidDropdown<T>>
    with SingleTickerProviderStateMixin {
  final _search = TextEditingController();
  final _trigger = FocusNode();
  late final _motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
    reverseDuration: const Duration(milliseconds: 380),
    value: widget.expanded ? 1 : 0,
  );
  late final _spring = CurvedAnimation(
    parent: _motion,
    curve: const Cubic(.3, 1.15, .5, 1),
    reverseCurve: const Cubic(.4, 0, .7, 1),
  );
  late final _height = CurvedAnimation(
    parent: _motion,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );
  bool _reduced = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.disableAnimationsOf(context);
    _animate();
  }

  @override
  void didUpdateWidget(LiquidDropdown<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.expanded != widget.expanded) {
      // Keep filtered options stable while closing; start the next opening fresh.
      if (widget.expanded) _search.clear();
      _animate();
    }
  }

  void _animate() {
    if (_reduced) {
      _motion.value = widget.expanded ? 1 : 0;
    } else if (widget.expanded) {
      _motion.forward();
    } else {
      _motion.reverse();
    }
  }

  @override
  void dispose() {
    _spring.dispose();
    _height.dispose();
    _motion.dispose();
    _search.dispose();
    _trigger.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final valueColor = !widget.enabled
        ? colors.onSurfaceVariant
        : widget.value == null
        ? colors.onSurface
        : widget.selectedValueColor ?? colors.onSurface;
    final filter = _search.text.trim().toLowerCase();
    final choices = widget.values
        .where((value) => widget.label(value).toLowerCase().contains(filter))
        .toList();
    final menu = ExcludeFocus(
      excluding: !widget.expanded,
      child: ExcludeSemantics(
        excluding: !widget.expanded,
        child: IgnorePointer(
          ignoring: !widget.expanded,
          child: Column(
            children: [
              const Divider(height: 1),
              if (widget.searchable)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: TextField(
                    controller: _search,
                    decoration: const InputDecoration(
                      labelText: 'Search exams',
                      prefixIcon: Center(
                        widthFactor: 1,
                        heightFactor: 1,
                        child: DesignIcon(DesignGlyph.search),
                      ),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              if (choices.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'No choices found. Change the filter or try again later.',
                  ),
                ),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 260),
                child: ListView.builder(
                  shrinkWrap: true,
                  primary: false,
                  padding: const EdgeInsets.fromLTRB(6, 4, 6, 8),
                  itemCount: choices.length,
                  itemBuilder: (context, index) {
                    final item = choices[index];
                    final selected =
                        widget.value != null &&
                        widget.label(widget.value as T) == widget.label(item);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Material(
                        color: selected
                            ? colors.primaryContainer
                            : Colors.transparent,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: ListTile(
                          selected: selected,
                          minVerticalPadding: 12,
                          title: Text(widget.label(item)),
                          trailing: selected
                              ? DesignIcon(
                                  DesignGlyph.listChecks,
                                  color: colors.primary,
                                )
                              : null,
                          onTap: widget.enabled
                              ? () {
                                  _trigger.requestFocus();
                                  widget.onChanged(item);
                                }
                              : null,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return CallbackShortcuts(
      bindings: {
        if (widget.expanded)
          const SingleActivator(LogicalKeyboardKey.escape): () {
            widget.onToggle();
            _trigger.requestFocus();
          },
        if (!widget.expanded && widget.enabled)
          const SingleActivator(LogicalKeyboardKey.arrowDown): widget.onToggle,
      },
      child: AnimatedContainer(
        duration: _reduced ? Duration.zero : const Duration(milliseconds: 220),
        decoration: BoxDecoration(
          color: widget.expanded ? colors.surface : colors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: widget.expanded
                ? colors.primary.withValues(alpha: .55)
                : colors.outlineVariant,
            width: 1.5,
          ),
          boxShadow: widget.expanded
              ? [
                  BoxShadow(
                    color: colors.shadow.withValues(alpha: .08),
                    offset: const Offset(0, 10),
                    blurRadius: 22,
                  ),
                ]
              : null,
        ),
        child: Material(
          type: MaterialType.transparency,
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                button: true,
                expanded: widget.expanded,
                enabled: widget.enabled,
                child: InkWell(
                  focusNode: _trigger,
                  onTap: widget.enabled ? widget.onToggle : null,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 58),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              widget.value == null
                                  ? widget.prompt
                                  : widget.label(widget.value as T),
                              style: TextStyle(color: valueColor),
                            ),
                          ),
                          const SizedBox(width: 12),
                          RotationTransition(
                            turns: Tween<double>(
                              begin: 0,
                              end: .5,
                            ).animate(_spring),
                            child: const RotatedBox(
                              quarterTurns: 1,
                              child: DesignIcon(DesignGlyph.next),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              AnimatedBuilder(
                animation: _motion,
                child: menu,
                builder: (context, child) => Offstage(
                  offstage: _motion.isDismissed,
                  child: ClipRect(
                    child: Align(
                      alignment: Alignment.topCenter,
                      heightFactor: _height.value.clamp(0, 1),
                      child: child,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
