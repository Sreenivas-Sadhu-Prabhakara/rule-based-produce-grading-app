import 'package:flutter_test/flutter_test.dart';
import 'package:produce_grader/domain/export.dart';
import 'package:produce_grader/domain/grader.dart';
import 'package:produce_grader/domain/lot.dart';
import 'package:produce_grader/domain/templates.dart';

void main() {
  final standard = exampleIndiaFresh('s1');
  const shell = Lot(
    id: 'L-7',
    farmer: '=HYPERLINK("x")',
    collectionPoint: 'Yard, Gate 2',
    netGrams: 250500,
    assessments: [],
  );
  final lot = shell.withAssessment(
    assess(
      lot: shell,
      standard: standard,
      sample: Sample(
        sizesMm: [...List.filled(17, 55), 45, 45, 45],
        moistureTenths: const [],
        sampleUnits: 20,
        defectiveUnits: 1,
        defectNote: 'bruised',
      ),
      grader: 'Asha',
      at: DateTime.utc(2026, 12, 8, 4),
    ),
  );

  test('the slip states result, price, every test and both hashes', () {
    final slip = gradingSlip(lot, lot.current);
    expect(slip, contains('GRADING SLIP — lot L-7'));
    expect(slip, contains('Net weight: 250.500 kg'));
    expect(slip, contains('RESULT: Grade II'));
    expect(slip, contains('Price band: ₹18.00–₹23.00 per kg'));
    expect(slip, contains('Lot value:  ₹4,509.00–₹5,761.50'));
    expect(slip, contains('Grade I: FAIL'));
    expect(slip, contains('FAIL size ≥ 50 mm, at most 5.0% undersize'));
    expect(slip, contains('Grade II: PASS'));
    expect(slip, contains('Defects seen: bruised'));
    expect(slip, contains('Photo SHA-256: no photo'));
    expect(slip, contains('Record SHA-256: ${lot.current.recordSha256}'));
    expect(slip, contains('check current rules'));
  });

  test('CSV has one row per assessment, quoted and formula-safe', () {
    final csv = registerCsv([lot]);
    final lines = csv.trimRight().split('\r\n');
    expect(lines, hasLength(2));
    expect(lines.first, registerHeader.join(','));
    expect(
      lines[1],
      startsWith('L-7,"\'=HYPERLINK(""x"")","Yard, Gate 2",250.500,'),
    );
    expect(
      lines[1],
      contains(',graded,Grade II,INR,18.00,23.00,4509.00,5761.50,'),
    );
    expect(lines[1], endsWith(lot.current.recordSha256));
  });
}
