import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../domain/fixed.dart';
import '../domain/grader.dart';
import '../domain/standard.dart';
import 'theme.dart';

/// The grade, the price band, and every test that led there.
class ResultCard extends StatelessWidget {
  const ResultCard({
    required this.result,
    required this.currency,
    this.price,
    super.key,
  });

  final GradeResult result;
  final PriceBand? price;
  final Currency currency;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = price;
    final headColor = switch (result.outcome) {
      Outcome.graded => AppTheme.passInk,
      Outcome.belowGrade => AppTheme.failInk,
      Outcome.incomplete => theme.colorScheme.outline,
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Result', style: theme.textTheme.labelLarge),
            Text(
              result.label,
              key: const Key('result-label'),
              style: theme.textTheme.headlineMedium?.copyWith(color: headColor),
            ),
            if (result.outcome == Outcome.incomplete)
              Text('Still to measure: ${result.missing.join(', ')}.'),
            if (result.outcome == Outcome.belowGrade)
              const Text('The sample failed every grade in the standard.'),
            if (p != null) ...[
              const SizedBox(height: 8),
              Text(
                'Price band ${formatMoney(p.perKgMinMinor, currency.symbol)}'
                '–${formatMoney(p.perKgMaxMinor, currency.symbol)} per kg',
                style: theme.textTheme.titleMedium,
              ),
              Text(
                'Lot value ${formatMoney(p.lotMinMinor, currency.symbol)}'
                '–${formatMoney(p.lotMaxMinor, currency.symbol)}',
              ),
            ],
            for (final t in result.trials) ...[
              const Divider(height: 24),
              Text(
                '${t.grade} — ${t.passed ? 'passed' : 'not met'}',
                style: theme.textTheme.titleMedium,
              ),
              for (final c in t.checks)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        c.passed ? Icons.check_circle : Icons.cancel,
                        size: 20,
                        color: c.passed ? AppTheme.passInk : AppTheme.failInk,
                        semanticLabel: c.passed ? 'pass' : 'fail',
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Needs ${c.required}. Found ${c.observed}.',
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Shows text the grader may want to copy (a slip, the CSV register).
Future<void> showTextDialog(
  BuildContext context, {
  required String title,
  required String text,
}) {
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: SelectableText(
            text,
            style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: text));
            if (context.mounted) Navigator.of(context).pop();
            if (context.mounted) {
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(const SnackBar(content: Text('Copied')));
            }
          },
          child: const Text('Copy'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}

Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String body,
  required String action,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(action),
        ),
      ],
    ),
  );
  return ok ?? false;
}
