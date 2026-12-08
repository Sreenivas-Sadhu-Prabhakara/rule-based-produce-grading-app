/// Plain-text outputs: the grading slip a farmer can keep, and the lot
/// register as CSV for the procurement office.
library;

import 'fixed.dart';
import 'grader.dart';
import 'lot.dart';

String _kg(int grams) => formatScaled(grams, 3);

String _stamp(DateTime at) {
  final t = at.toLocal();
  String two(int v) => v.toString().padLeft(2, '0');
  return '${t.year}-${two(t.month)}-${two(t.day)} ${two(t.hour)}:${two(t.minute)}';
}

/// The grading slip for one assessment of [lot], as plain text.
String gradingSlip(Lot lot, Assessment a) {
  final sym = a.standard.currency.symbol;
  final b = StringBuffer()
    ..writeln('GRADING SLIP — lot ${lot.id}')
    ..writeln('Farmer: ${lot.farmer}')
    ..writeln('Collection point: ${lot.collectionPoint}')
    ..writeln('Net weight: ${_kg(lot.netGrams)} kg')
    ..writeln('Graded: ${_stamp(a.at)} by ${a.grader}')
    ..writeln(
      'Standard: ${a.standard.commodity} (revision ${a.standard.revision})',
    )
    ..writeln('Source: ${a.standard.source}');
  if (a.reason.isNotEmpty) b.writeln('Re-grade reason: ${a.reason}');
  b
    ..writeln()
    ..writeln('RESULT: ${a.result.label}');
  if (a.result.outcome == Outcome.incomplete) {
    b.writeln('Still to measure: ${a.result.missing.join(', ')}');
  }
  final p = a.price;
  if (p != null) {
    b
      ..writeln(
        'Price band: ${formatMoney(p.perKgMinMinor, sym)}–'
        '${formatMoney(p.perKgMaxMinor, sym)} per kg',
      )
      ..writeln(
        'Lot value:  ${formatMoney(p.lotMinMinor, sym)}–'
        '${formatMoney(p.lotMaxMinor, sym)}',
      );
  }
  b
    ..writeln()
    ..writeln(
      'Sample: ${a.sample.sampleUnits} units inspected, '
      '${a.sample.defectiveUnits} defective',
    );
  if (a.sample.sizesMm.isNotEmpty) {
    b.writeln('Sizes (mm): ${a.sample.sizesMm.join(', ')}');
  }
  if (a.sample.moistureTenths.isNotEmpty) {
    b.writeln(
      'Moisture (%): '
      '${a.sample.moistureTenths.map((v) => formatScaled(v, 1)).join(', ')}',
    );
  }
  if (a.sample.defectNote.isNotEmpty) {
    b.writeln('Defects seen: ${a.sample.defectNote}');
  }
  b.writeln();
  for (final t in a.result.trials) {
    b.writeln('${t.grade}: ${t.passed ? 'PASS' : 'FAIL'}');
    for (final c in t.checks) {
      b.writeln(
        '  ${c.passed ? 'ok  ' : 'FAIL'} ${c.required} — observed ${c.observed}',
      );
    }
  }
  b
    ..writeln()
    ..writeln('Photo SHA-256: ${a.photoSha256 ?? 'no photo'}')
    ..writeln('Record SHA-256: ${a.recordSha256}');
  return b.toString();
}

String _csvField(String v) {
  // Leading = + - @ would make a spreadsheet run the cell as a formula.
  final safe = RegExp(r'^[=+\-@\t\r]').hasMatch(v) ? "'$v" : v;
  return RegExp(r'[",\n\r]').hasMatch(safe)
      ? '"${safe.replaceAll('"', '""')}"'
      : safe;
}

const List<String> registerHeader = [
  'lot',
  'farmer',
  'collection_point',
  'net_kg',
  'commodity',
  'standard_revision',
  'assessment',
  'graded_at',
  'grader',
  'outcome',
  'grade',
  'currency',
  'price_min_per_kg',
  'price_max_per_kg',
  'lot_value_min',
  'lot_value_max',
  'reason',
  'photo_sha256',
  'record_sha256',
];

/// Every assessment of every lot, one row each, oldest first within a lot.
String registerCsv(List<Lot> lots) {
  final rows = <List<String>>[registerHeader];
  for (final lot in lots) {
    for (var i = 0; i < lot.assessments.length; i++) {
      final a = lot.assessments[i];
      final p = a.price;
      String money(int? v) => v == null ? '' : formatScaled(v, 2);
      rows.add([
        lot.id,
        lot.farmer,
        lot.collectionPoint,
        _kg(lot.netGrams),
        a.standard.commodity,
        '${a.standard.revision}',
        '${i + 1}',
        a.at.toUtc().toIso8601String(),
        a.grader,
        a.result.outcome.name,
        a.result.gradeName ?? '',
        a.standard.currency.code,
        money(p?.perKgMinMinor),
        money(p?.perKgMaxMinor),
        money(p?.lotMinMinor),
        money(p?.lotMaxMinor),
        a.reason,
        a.photoSha256 ?? '',
        a.recordSha256,
      ]);
    }
  }
  return '${rows.map((r) => r.map(_csvField).join(',')).join('\r\n')}\r\n';
}
