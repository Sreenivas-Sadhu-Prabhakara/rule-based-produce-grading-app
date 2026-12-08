import 'package:flutter/material.dart';

import '../domain/export.dart';
import '../domain/fixed.dart';
import '../domain/lot.dart';
import 'grade_screen.dart';
import 'scope.dart';
import 'theme.dart';
import 'widgets.dart';

/// One lot's evidence: every assessment, oldest first, each with its sample,
/// its tests, its photo and a check that the record has not been altered.
class LotScreen extends StatelessWidget {
  const LotScreen({required this.lotId, super.key});

  final String lotId;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final lot = store.register.lotById(lotId);
    if (lot == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(
          child: Text('This lot is no longer in the register.'),
        ),
      );
    }
    final theme = Theme.of(context);
    final canRegrade = store.register.standards.isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: Text('Lot ${lot.id}'),
        actions: [
          IconButton(
            tooltip: 'Delete lot',
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              final ok = await confirm(
                context,
                title: 'Delete lot ${lot.id}?',
                body:
                    'Its grades, photos and evidence are removed from this '
                    'phone. There is no other copy unless you exported one.',
                action: 'Delete',
              );
              if (!ok || !context.mounted) return;
              Navigator.of(context).pop();
              await StoreScope.read(context).deleteLot(lot.id);
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(lot.farmer, style: theme.textTheme.titleLarge),
          Text(
            '${lot.collectionPoint.isEmpty ? '' : '${lot.collectionPoint} · '}'
            '${formatScaled(lot.netGrams, 3)} kg net',
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: canRegrade
                    ? () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => GradeScreen(regradeLotId: lot.id),
                        ),
                      )
                    : null,
                icon: const Icon(Icons.gavel),
                label: const Text('Dispute: re-grade'),
              ),
              OutlinedButton.icon(
                onPressed: () => showTextDialog(
                  context,
                  title: 'Grading slip',
                  text: gradingSlip(lot, lot.current),
                ),
                icon: const Icon(Icons.receipt_long),
                label: const Text('Slip'),
              ),
            ],
          ),
          for (var i = lot.assessments.length - 1; i >= 0; i--)
            _AssessmentView(lot: lot, index: i),
        ],
      ),
    );
  }
}

class _AssessmentView extends StatelessWidget {
  const _AssessmentView({required this.lot, required this.index});

  final Lot lot;
  final int index;

  @override
  Widget build(BuildContext context) {
    final a = lot.assessments[index];
    final theme = Theme.of(context);
    final photo = StoreScope.of(context).photo(a.photoSha256);
    final intact = verifyAssessment(lot, a) && regradeMatches(a);
    final current = index == lot.assessments.length - 1;
    final t = a.at.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');

    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${index == 0 ? 'First grading' : 'Re-grade $index'}'
            '${current ? ' — stands' : ' — superseded'}',
            style: theme.textTheme.titleMedium,
          ),
          Text(
            '${t.year}-${two(t.month)}-${two(t.day)} ${two(t.hour)}:${two(t.minute)}'
            ' · ${a.grader} · ${a.standard.commodity} rev ${a.standard.revision}',
          ),
          if (a.reason.isNotEmpty) Text('Reason: ${a.reason}'),
          Row(
            children: [
              Icon(
                intact ? Icons.verified : Icons.report,
                color: intact ? AppTheme.passInk : AppTheme.failInk,
                size: 20,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  intact
                      ? 'Record intact: fingerprint and grade both re-check.'
                      : 'Record ALTERED: it no longer matches its fingerprint '
                            'or its own measurements.',
                ),
              ),
            ],
          ),
          if (photo != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.memory(photo, height: 160, fit: BoxFit.cover),
              ),
            )
          else if (a.photoSha256 != null)
            const Text('Photo recorded but not on this phone.'),
          const SizedBox(height: 8),
          ResultCard(
            result: a.result,
            price: a.price,
            currency: a.standard.currency,
          ),
          SelectableText(
            'Record SHA-256 ${a.recordSha256}',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
