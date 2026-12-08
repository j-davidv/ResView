import 'dart:async';

import 'package:flutter/material.dart';

import '../domain/models.dart';
import '../data/exam_repository.dart';
import '../data/internet_access.dart';
import 'design.dart';
import 'shared.dart';
import 'liquid_dropdown.dart';
import 'motion.dart';

class SelectedExam {
  const SelectedExam(this.exam, this.sitting, this.categoryId);
  final Exam exam;
  final Sitting sitting;
  final String categoryId;
  ExamSelection get selection => ExamSelection(exam.id, sitting.id, categoryId);
  String get details => sitting.categories.length <= 1
      ? sitting.label
      : '${sitting.label}\n${sitting.categories[categoryId] ?? categoryId}';
  String get description => '${exam.title}\n$details';
}

class ExamSelectionScreen extends StatefulWidget {
  const ExamSelectionScreen({
    required this.repository,
    required this.onSelected,
    this.current,
    this.internetCheck = InternetAccess.check,
    super.key,
  });
  final ExamRepository repository;
  final ValueChanged<SelectedExam> onSelected;
  final SelectedExam? current;
  final Future<bool?> Function() internetCheck;
  @override
  State<ExamSelectionScreen> createState() => _ExamSelectionState();
}

class _ExamSelectionState extends State<ExamSelectionScreen> {
  List<Exam> _exams = [];
  List<Sitting> _sittings = [];
  Exam? _exam;
  Sitting? _sitting;
  String? _category;
  DateTimeRange? _range;
  String? _expanded;
  bool _busy = true, _failed = false, _offline = false;
  int _loadGeneration = 0;
  String get _categoryLabel =>
      _exam?.title.contains('Professional Teachers') == true
      ? 'Teaching level'
      : 'Category';
  @override
  void initState() {
    super.initState();
    _exam = widget.current?.exam;
    _sitting = widget.current?.sitting;
    _category = widget.current?.categoryId;
    _load();
  }

  Future<void> _load({bool catalog = true}) async {
    final generation = ++_loadGeneration;
    final examId = _exam?.id;
    bool current() => mounted && generation == _loadGeneration;
    setState(() {
      _busy = true;
      _failed = false;
      _offline = false;
    });
    try {
      if (await widget.internetCheck() == false) {
        if (current()) {
          setState(() {
            _failed = true;
            _offline = true;
          });
        }
        return;
      }
      if (catalog) {
        final exams = await widget.repository.loadCatalog();
        if (!current()) return;
        setState(() => _exams = exams);
      }
      final sittings = examId == null
          ? <Sitting>[]
          : await widget.repository.loadSittings(examId);
      if (current()) setState(() => _sittings = sittings);
    } catch (_) {
      if (!current()) return;
      final offline = await widget.internetCheck() == false;
      if (current()) {
        setState(() {
          _failed = true;
          _offline = offline;
        });
      }
    } finally {
      if (current()) setState(() => _busy = false);
    }
  }

  void _chooseExam(Exam exam) {
    final changed = _exam?.id != exam.id;
    setState(() {
      _expanded = null;
      _exam = exam;
      if (changed) {
        _sittings = [];
        _sitting = null;
        _category = null;
        _range = null;
      }
    });
    if (changed) unawaited(_load(catalog: false));
  }

  Widget _followUp(Widget child) => MediaQuery.disableAnimationsOf(context)
      ? child
      : AnimatedSize(
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: child,
        );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Heading('Choose your exam', top: 0),
      const Text('Choose a sitting to see its official results.'),
      const SizedBox(height: 16),
      if (_busy && _exams.isEmpty)
        const KikoProgressBar(label: 'Loading exam catalog'),
      if (_failed && _offline)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: Column(
            children: [
              Image.asset(
                'assets/mascot/kiko-crying.png',
                width: 148,
                height: 164,
                fit: BoxFit.contain,
                excludeFromSemantics: true,
              ),
              const SizedBox(height: 12),
              Text(
                'You’re offline',
                style: Theme.of(context).textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              const Text(
                'You’re not connected to the internet. Connect to Wi-Fi or mobile data, then tap Retry to load the exam catalog.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton(onPressed: _load, child: const Text('Retry')),
            ],
          ),
        ),
      if (_failed && !_offline)
        Notice(
          'Exam catalog unavailable',
          'We could not retrieve the official catalog. Try again when the service is available.',
          glyph: DesignGlyph.unreachable,
          centered: true,
          action: FilledButton(onPressed: _load, child: const Text('Retry')),
        ),
      if (!_busy && !_failed && _exams.isEmpty)
        Notice(
          'No exams available',
          'The official catalog has not yet been made available.',
          action: OutlinedButton(onPressed: _load, child: const Text('Retry')),
        ),
      if (!_failed && _exams.isNotEmpty) ...[
        const Heading('Exam'),
        LiquidDropdown<Exam>(
          prompt: 'Choose exam',
          values: _exams,
          value: _exam,
          label: (exam) => exam.title,
          searchable: true,
          selectedValueColor: Theme.of(context).brightness == Brightness.light
              ? Theme.of(context).colorScheme.primary
              : null,
          expanded: _expanded == 'exam',
          onToggle: () =>
              setState(() => _expanded = _expanded == 'exam' ? null : 'exam'),
          onChanged: _chooseExam,
        ),
        _followUp(
          _exam == null
              ? const SizedBox(width: double.infinity)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Heading('Sitting / date range'),
                    LiquidDropdown<Sitting>(
                      prompt: _busy ? 'Loading sittings…' : 'Choose sitting',
                      values: _sittings
                          .where(
                            (s) =>
                                _range == null ||
                                (!s.end.isBefore(_range!.start) &&
                                    !s.start.isAfter(_range!.end)),
                          )
                          .toList(),
                      value: _sitting,
                      label: (s) => s.label,
                      enabled: !_busy,
                      expanded: _expanded == 'sitting',
                      onToggle: () => setState(
                        () => _expanded = _expanded == 'sitting'
                            ? null
                            : 'sitting',
                      ),
                      onChanged: (s) => setState(() {
                        _sitting = s;
                        _category = s.categories.length == 1
                            ? s.categories.keys.single
                            : null;
                        _expanded = null;
                      }),
                    ),
                    TextButton.icon(
                      onPressed: _busy
                          ? null
                          : () async {
                              final range = await showDateRangePicker(
                                context: context,
                                firstDate: DateTime(2000),
                                lastDate: DateTime(2100),
                                initialDateRange: _range,
                              );
                              if (range != null && mounted) {
                                setState(() {
                                  _range = range;
                                  _expanded = null;
                                });
                              }
                            },
                      icon: const DesignIcon(DesignGlyph.sitting),
                      label: Text(
                        _range == null
                            ? 'Filter sitting dates'
                            : '${dateLabel(_range!.start)} – ${dateLabel(_range!.end)}',
                      ),
                    ),
                    if (_range != null)
                      TextButton(
                        onPressed: () => setState(() => _range = null),
                        child: const Text('Clear date filter'),
                      ),
                    if (_sitting != null &&
                        _sitting!.categories.length > 1) ...[
                      Heading(_categoryLabel),
                      LiquidDropdown<String>(
                        prompt: 'Choose ${_categoryLabel.toLowerCase()}',
                        values: _sitting!.categories.keys.toList(),
                        value: _category,
                        label: (c) => _sitting!.categories[c]!,
                        expanded: _expanded == 'category',
                        onToggle: () => setState(
                          () => _expanded = _expanded == 'category'
                              ? null
                              : 'category',
                        ),
                        onChanged: (c) => setState(() {
                          _category = c;
                          _expanded = null;
                        }),
                      ),
                    ],
                  ],
                ),
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed:
              _exam == null || _sitting == null || _category == null || _busy
              ? null
              : () => widget.onSelected(
                  SelectedExam(_exam!, _sitting!, _category!),
                ),
          child: Text(
            widget.current == null ? 'View results' : 'Apply selection',
          ),
        ),
      ],
    ],
  );
}
