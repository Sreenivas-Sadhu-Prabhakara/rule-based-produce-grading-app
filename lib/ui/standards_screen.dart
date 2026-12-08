import 'package:flutter/material.dart';

import '../domain/fixed.dart';
import '../domain/standard.dart';
import 'scope.dart';
import 'widgets.dart';

/// The grade standards this centre grades against.
class StandardsScreen extends StatelessWidget {
  const StandardsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final theme = Theme.of(context);

    Future<void> add({required bool philippines}) async {
      final s = await store.addTemplate(philippines: philippines);
      if (!context.mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => StandardEditScreen(standard: s),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Standards')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Templates carry placeholder numbers. Before grading, replace '
            'every limit and price with the figures from the published '
            'standard for your commodity, and update the source line.',
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              OutlinedButton(
                onPressed: () => add(philippines: false),
                child: const Text('New from India template (₹)'),
              ),
              OutlinedButton(
                onPressed: () => add(philippines: true),
                child: const Text('New from Philippines template (₱)'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (final s in store.register.standards)
            Card(
              child: ListTile(
                title: Text('${s.commodity} · rev ${s.revision}'),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final g in s.grades)
                      Text('${g.name}: ${describeGrade(g, s.currency)}'),
                    Text(s.source, style: theme.textTheme.bodySmall),
                  ],
                ),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => StandardEditScreen(standard: s),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _GradeFields {
  _GradeFields(GradeRule g)
    : name = TextEditingController(text: g.name),
      minSize = TextEditingController(text: g.minSizeMm?.toString() ?? ''),
      undersize = TextEditingController(
        text: formatScaled(g.maxUndersizePermille, 1),
      ),
      moisture = TextEditingController(
        text: g.maxMoistureTenths == null
            ? ''
            : formatScaled(g.maxMoistureTenths!, 1),
      ),
      defects = TextEditingController(
        text: g.maxDefectPermille == null
            ? ''
            : formatScaled(g.maxDefectPermille!, 1),
      ),
      priceMin = TextEditingController(text: formatScaled(g.priceMinMinor, 2)),
      priceMax = TextEditingController(text: formatScaled(g.priceMaxMinor, 2));

  final TextEditingController name;
  final TextEditingController minSize;
  final TextEditingController undersize;
  final TextEditingController moisture;
  final TextEditingController defects;
  final TextEditingController priceMin;
  final TextEditingController priceMax;

  List<TextEditingController> get all => [
    name, minSize, undersize, moisture, defects, priceMin, priceMax, //
  ];

  /// The rule these fields describe, or an error naming the bad field.
  (GradeRule?, String?) read() {
    int? optional(TextEditingController c, int decimals) =>
        c.text.trim().isEmpty ? null : parseScaled(c.text, decimals);
    bool bad(TextEditingController c, int decimals) =>
        c.text.trim().isNotEmpty && parseScaled(c.text, decimals) == null;
    final label = name.text.trim().isEmpty ? 'A grade' : name.text.trim();
    if (bad(minSize, 0)) return (null, '$label: size must be whole mm.');
    if (bad(undersize, 1) || bad(moisture, 1) || bad(defects, 1)) {
      return (null, '$label: percentages take at most one decimal.');
    }
    final pMin = parseScaled(priceMin.text, 2);
    final pMax = parseScaled(priceMax.text, 2);
    if (pMin == null || pMax == null) {
      return (null, '$label: enter both prices, e.g. 24.50.');
    }
    return (
      GradeRule(
        name: name.text.trim(),
        minSizeMm: optional(minSize, 0),
        maxUndersizePermille: optional(undersize, 1) ?? 0,
        maxMoistureTenths: optional(moisture, 1),
        maxDefectPermille: optional(defects, 1),
        priceMinMinor: pMin,
        priceMaxMinor: pMax,
      ),
      null,
    );
  }

  void dispose() {
    for (final c in all) {
      c.dispose();
    }
  }
}

/// Edits one standard. Saving bumps its revision; lots already graded keep
/// their own copy of the old rules.
class StandardEditScreen extends StatefulWidget {
  const StandardEditScreen({required this.standard, super.key});

  final GradeStandard standard;

  @override
  State<StandardEditScreen> createState() => _StandardEditScreenState();
}

class _StandardEditScreenState extends State<StandardEditScreen> {
  late final _commodity = TextEditingController(
    text: widget.standard.commodity,
  );
  late final _source = TextEditingController(text: widget.standard.source);
  late final _minSample = TextEditingController(
    text: '${widget.standard.minSampleUnits}',
  );
  late Currency _currency = widget.standard.currency;
  late final List<_GradeFields> _grades = [
    for (final g in widget.standard.grades) _GradeFields(g),
  ];
  List<String> _problems = const [];

  @override
  void dispose() {
    _commodity.dispose();
    _source.dispose();
    _minSample.dispose();
    for (final g in _grades) {
      g.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final rules = <GradeRule>[];
    for (final g in _grades) {
      final (rule, error) = g.read();
      if (error != null) {
        setState(() => _problems = [error]);
        return;
      }
      rules.add(rule!);
    }
    final minSample = parseScaled(_minSample.text, 0);
    if (minSample == null) {
      setState(() => _problems = ['Minimum sample must be a whole number.']);
      return;
    }
    final problems = await StoreScope.read(context).saveStandard(
      widget.standard.copyWith(
        commodity: _commodity.text.trim(),
        source: _source.text.trim(),
        currency: _currency,
        minSampleUnits: minSample,
        grades: rules,
      ),
    );
    if (!mounted) return;
    if (problems.isEmpty) {
      Navigator.of(context).pop();
    } else {
      setState(() => _problems = problems);
    }
  }

  Widget _f(TextEditingController c, String label, {double width = 150}) =>
      SizedBox(
        width: width,
        child: TextField(
          controller: c,
          decoration: InputDecoration(labelText: label, isDense: true),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text('Edit ${widget.standard.commodity}'),
        actions: [
          IconButton(
            tooltip: 'Delete standard',
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              final ok = await confirm(
                context,
                title: 'Delete this standard?',
                body:
                    'Lots already graded keep their own copy of these rules. '
                    'New lots can no longer be graded against it.',
                action: 'Delete',
              );
              if (!ok || !context.mounted) return;
              await StoreScope.read(context).deleteStandard(widget.standard.id);
              if (context.mounted) Navigator.of(context).pop();
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _commodity,
            decoration: const InputDecoration(labelText: 'Commodity'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _source,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: 'Source of the numbers (standard name, date copied)',
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              SegmentedButton<Currency>(
                segments: const [
                  ButtonSegment(value: Currency.inr, label: Text('₹ INR')),
                  ButtonSegment(value: Currency.php, label: Text('₱ PHP')),
                ],
                selected: {_currency},
                onSelectionChanged: (s) => setState(() => _currency = s.first),
              ),
              const SizedBox(width: 12),
              _f(_minSample, 'Min sample (units)'),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Best grade first. Leave a limit blank to skip that test. Prices '
            'are per kg.',
            style: theme.textTheme.bodySmall,
          ),
          for (var i = 0; i < _grades.length; i++)
            Card(
              margin: const EdgeInsets.only(top: 12),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _f(_grades[i].name, 'Grade name', width: 200),
                    _f(_grades[i].minSize, 'Min size (mm)'),
                    _f(_grades[i].undersize, 'Undersize allowed (%)'),
                    _f(_grades[i].moisture, 'Max moisture (%)'),
                    _f(_grades[i].defects, 'Max defective (%)'),
                    _f(_grades[i].priceMin, 'Price from /kg'),
                    _f(_grades[i].priceMax, 'Price to /kg'),
                    IconButton(
                      tooltip: 'Remove grade',
                      onPressed: () =>
                          setState(() => _grades.removeAt(i).dispose()),
                      icon: const Icon(Icons.remove_circle_outline),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => setState(
              () => _grades.add(
                _GradeFields(
                  const GradeRule(name: '', priceMinMinor: 0, priceMaxMinor: 0),
                ),
              ),
            ),
            icon: const Icon(Icons.add),
            label: const Text('Add a grade'),
          ),
          const SizedBox(height: 12),
          for (final p in _problems)
            Text(p, style: TextStyle(color: theme.colorScheme.error)),
          const SizedBox(height: 8),
          FilledButton(onPressed: _save, child: const Text('Save standard')),
          const SizedBox(height: 32),
        ],
      ),
    );
  }
}
