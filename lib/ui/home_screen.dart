import 'package:flutter/material.dart';

import '../domain/export.dart';
import '../domain/fixed.dart';
import '../domain/grader.dart';
import 'grade_screen.dart';
import 'lot_screen.dart';
import 'scope.dart';
import 'standards_screen.dart';
import 'theme.dart';
import 'widgets.dart';

/// The lot register: every lot graded here, newest first.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final register = store.register;
    final summary = register.summary();
    final theme = Theme.of(context);
    final noStandards = register.standards.isEmpty;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Produce Grader'),
        actions: [
          IconButton(
            tooltip: 'Export register (CSV)',
            icon: const Icon(Icons.table_view),
            onPressed: register.lots.isEmpty
                ? null
                : () => showTextDialog(
                    context,
                    title: 'Lot register (CSV)',
                    text: registerCsv(register.lots),
                  ),
          ),
          TextButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const StandardsScreen()),
            ),
            icon: const Icon(Icons.rule),
            label: const Text('Standards'),
          ),
        ],
      ),
      floatingActionButton: noStandards
          ? null
          : FloatingActionButton.extended(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const GradeScreen()),
              ),
              icon: const Icon(Icons.add),
              label: const Text('Grade a lot'),
            ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          if (!store.isPersistent || store.saveError != null)
            Card(
              color: theme.colorScheme.errorContainer,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  store.saveError ??
                      'This phone gave the app no storage. Grades work, '
                          'but nothing will be kept after it closes.',
                ),
              ),
            ),
          if (noStandards)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'No grade standard yet',
                      style: theme.textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Grading needs the rules first. Open Standards, start '
                      'from a template, and type in the limits and price '
                      'bands from the published standard for your commodity.',
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const StandardsScreen(),
                        ),
                      ),
                      child: const Text('Set up a standard'),
                    ),
                  ],
                ),
              ),
            )
          else
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Wrap(
                  spacing: 24,
                  runSpacing: 8,
                  children: [
                    _Stat('Lots', '${summary.lots}'),
                    for (final e in summary.byGrade.entries)
                      _Stat(e.key, '${e.value}'),
                    if (summary.belowGrade > 0)
                      _Stat('Below grade', '${summary.belowGrade}'),
                    _Stat(
                      'Re-graded',
                      '${summary.regraded}'
                          '${summary.regraded > 0 ? ' (${summary.changedOnRegrade} changed)' : ''}',
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 8),
          if (register.lots.isEmpty && !noStandards)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'No lots graded yet. Press "Grade a lot" to record the first.',
                textAlign: TextAlign.center,
              ),
            ),
          for (final lot in register.lots)
            Card(
              child: ListTile(
                minVerticalPadding: 12,
                title: Text('${lot.id} · ${lot.farmer}'),
                subtitle: Text(
                  '${lot.current.standard.commodity} · '
                  '${formatScaled(lot.netGrams, 3)} kg'
                  '${lot.disputed ? ' · re-graded' : ''}',
                ),
                trailing: Text(
                  lot.current.result.label,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: lot.current.result.outcome == Outcome.graded
                        ? AppTheme.passInk
                        : AppTheme.failInk,
                  ),
                ),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => LotScreen(lotId: lot.id),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(value, style: theme.textTheme.titleLarge),
        Text(label, style: theme.textTheme.bodySmall),
      ],
    );
  }
}
