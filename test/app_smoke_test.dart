import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:produce_grader/data/repository.dart';
import 'package:produce_grader/data/store.dart';
import 'package:produce_grader/domain/lot.dart';
import 'package:produce_grader/main.dart';

/// Runs the real widget tree over a register held in memory: set up a
/// standard, grade a lot, open its evidence, and re-grade it after a dispute.
Future<GraderStore> pumpApp(WidgetTester tester) async {
  // Tall enough that every form fits without scrolling the lazy ListView.
  tester.view.physicalSize = const Size(480, 3200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final store = GraderStore(Repository.unavailable());
  await tester.pumpWidget(GraderApp(store: store));
  await tester.pumpAndSettle();
  return store;
}

Future<void> type(WidgetTester tester, String label, String text) async {
  final field = find.widgetWithText(TextField, label);
  await tester.ensureVisible(field);
  await tester.enterText(field, text);
  await tester.pumpAndSettle();
}

Future<void> tapText(WidgetTester tester, String text) async {
  final f = find.text(text);
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('first run asks for a standard before any grading', (
    tester,
  ) async {
    await pumpApp(tester);
    expect(find.text('No grade standard yet'), findsOneWidget);
    expect(find.text('Grade a lot'), findsNothing);
    expect(
      find.textContaining('nothing will be kept'),
      findsOneWidget,
      reason: 'in-memory storage is announced, not hidden',
    );
  });

  testWidgets('grade a lot, inspect the evidence, re-grade on dispute', (
    tester,
  ) async {
    final store = await pumpApp(tester);

    await tapText(tester, 'Set up a standard');
    await tapText(tester, 'New from India template (₹)');
    expect(find.text('Edit Onion (example)'), findsOneWidget);
    await tapText(tester, 'Save standard');
    expect(store.register.standards.single.revision, 2);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tapText(tester, 'Grade a lot');
    final save = find.widgetWithText(FilledButton, 'Save grade to register');
    expect(tester.widget<FilledButton>(save).onPressed, isNull);

    await type(tester, 'Lot number (bag tag / receipt)', 'L-100');
    await type(tester, 'Farmer', 'Ramesh Patil');
    await type(tester, 'Net weight (kg)', '412.5');
    expect(find.text('Measure the sample before saving.'), findsOneWidget);

    // 17 big + 3 small: fails Grade I size tolerance, passes Grade II.
    await type(
      tester,
      'Unit sizes in mm, one per unit (e.g. 52 48 55)',
      '${List.filled(17, '55').join(' ')} 45 45 45',
    );
    await type(tester, 'Defective units', '1');
    expect(find.byKey(const Key('result-label')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('result-label'))).data,
      'Grade II',
    );
    expect(find.text('Price band ₹18.00–₹23.00 per kg'), findsOneWidget);
    expect(find.text('Lot value ₹7,425.00–₹9,487.50'), findsOneWidget);
    expect(tester.widget<FilledButton>(save).onPressed, isNull);

    await type(tester, 'Graded by', 'Asha');
    expect(tester.widget<FilledButton>(save).onPressed, isNotNull);
    await tapText(tester, 'Save grade to register');

    final lot = store.register.lots.single;
    expect(lot.current.result.gradeName, 'Grade II');
    expect(verifyAssessment(lot, lot.current), isTrue);
    expect(find.text('L-100 · Ramesh Patil'), findsOneWidget);

    await tapText(tester, 'L-100 · Ramesh Patil');
    expect(find.textContaining('Record intact'), findsOneWidget);

    await tapText(tester, 'Dispute: re-grade');
    await type(
      tester,
      'Unit sizes in mm, one per unit (e.g. 52 48 55)',
      List.filled(20, '56').join(' '),
    );
    await type(tester, 'Defective units', '0');
    final saveRegrade = find.widgetWithText(FilledButton, 'Save re-grade');
    expect(
      tester.widget<FilledButton>(saveRegrade).onPressed,
      isNull,
      reason: 'a re-grade needs a reason',
    );
    await type(tester, 'Reason for re-grade', 'Farmer disputes size count');
    await tapText(tester, 'Save re-grade');

    final regraded = store.register.lots.single;
    expect(regraded.assessments, hasLength(2));
    expect(regraded.assessments.first.result.gradeName, 'Grade II');
    expect(regraded.current.result.gradeName, 'Grade I');
    expect(find.text('Re-grade 1 — stands'), findsOneWidget);
    expect(find.text('First grading — superseded'), findsOneWidget);
    expect(find.textContaining('Record intact'), findsNWidgets(2));
  });
}
