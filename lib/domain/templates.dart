/// Starting templates for a new standard.
///
/// These are SHAPES, not the law. The grade names follow the designations
/// the two systems use (AGMARK grades in India; Extra Class / Class I /
/// Class II in Philippine National Standards for fresh produce), but every
/// number below is a placeholder for the grader to overwrite with the
/// figures in the published standard for their commodity. The source line
/// says so, and is printed on every slip until it is changed.
library;

import 'standard.dart';

const String placeholderSource =
    'EXAMPLE THRESHOLDS — replace with the published figures and '
    'check current rules before use';

/// Size- and defect-graded fresh produce, Indian collection centre.
GradeStandard exampleIndiaFresh(String id) => GradeStandard(
  id: id,
  commodity: 'Onion (example)',
  source:
      'AGMARK grade designations; thresholds: $placeholderSource '
      '(Agricultural Produce (Grading and Marking) Act, 1937 and the '
      'commodity\'s Grading and Marking Rules)',
  currency: Currency.inr,
  minSampleUnits: 20,
  grades: const [
    GradeRule(
      name: 'Grade I',
      minSizeMm: 50,
      maxUndersizePermille: 50,
      maxDefectPermille: 30,
      priceMinMinor: 2400,
      priceMaxMinor: 2800,
    ),
    GradeRule(
      name: 'Grade II',
      minSizeMm: 40,
      maxUndersizePermille: 100,
      maxDefectPermille: 60,
      priceMinMinor: 1800,
      priceMaxMinor: 2300,
    ),
    GradeRule(
      name: 'Grade III',
      minSizeMm: 30,
      maxUndersizePermille: 150,
      maxDefectPermille: 100,
      priceMinMinor: 1200,
      priceMaxMinor: 1700,
    ),
  ],
);

/// Moisture- and defect-graded dry produce, Philippine buying station.
GradeStandard examplePhilippinesDry(String id) => GradeStandard(
  id: id,
  commodity: 'Dried corn grain (example)',
  source:
      'Philippine National Standard class names; thresholds: '
      '$placeholderSource (PNS/BAFS standard for the commodity, '
      'Department of Agriculture)',
  currency: Currency.php,
  minSampleUnits: 100,
  grades: const [
    GradeRule(
      name: 'Extra Class',
      maxMoistureTenths: 140,
      maxDefectPermille: 20,
      priceMinMinor: 1900,
      priceMaxMinor: 2100,
    ),
    GradeRule(
      name: 'Class I',
      maxMoistureTenths: 140,
      maxDefectPermille: 50,
      priceMinMinor: 1700,
      priceMaxMinor: 1890,
    ),
    GradeRule(
      name: 'Class II',
      maxMoistureTenths: 150,
      maxDefectPermille: 100,
      priceMinMinor: 1450,
      priceMaxMinor: 1690,
    ),
  ],
);
