/// Exact decimal numbers as scaled integers.
///
/// Every measured quantity and every price in the app is an integer in a
/// fixed unit: millimetres, tenths of a percent, grams, paise or centavos.
/// A grade decision that flips on a floating-point rounding error is exactly
/// the kind of dispute this app exists to end, so no `double` ever reaches a
/// comparison or a sum.
library;

/// Parses a plain decimal such as `12`, `12.5` or `1,250.75` into an integer
/// scaled by `10^decimals`. Returns null for anything else, including more
/// fractional digits than [decimals], a sign, or an exponent.
int? parseScaled(String input, int decimals) {
  final text = input.trim().replaceAll(',', '').replaceAll('_', '');
  if (text.isEmpty) return null;
  final match = RegExp(r'^(\d*)(?:\.(\d*))?$').firstMatch(text);
  if (match == null) return null;
  final whole = match.group(1) ?? '';
  final frac = match.group(2) ?? '';
  if (whole.isEmpty && frac.isEmpty) return null;
  if (frac.length > decimals) return null;
  // Twelve whole digits is far beyond any lot, price or measurement, and
  // keeps the product of two values inside a 64-bit int.
  if (whole.length > 12) return null;
  final padded = frac.padRight(decimals, '0');
  return int.parse('${whole.isEmpty ? '0' : whole}$padded');
}

/// Formats a scaled integer back to a decimal string with exactly
/// [decimals] fractional digits, e.g. `formatScaled(125, 1)` is `12.5`.
String formatScaled(int value, int decimals) {
  final negative = value < 0;
  final digits = value.abs().toString().padLeft(decimals + 1, '0');
  final cut = digits.length - decimals;
  final whole = digits.substring(0, cut);
  final frac = digits.substring(cut);
  final body = decimals == 0 ? whole : '$whole.$frac';
  return negative ? '-$body' : body;
}

/// `numerator / denominator` rounded half-up to the nearest integer.
/// Both must be non-negative and the denominator positive.
int divRoundHalfUp(int numerator, int denominator) {
  assert(denominator > 0 && numerator >= 0);
  return (numerator * 2 + denominator) ~/ (denominator * 2);
}

/// Parses a list such as `52, 48 50 47` into scaled integers. Separators may
/// be commas, semicolons, spaces or new lines — but note a comma between two
/// values is a separator here, never a thousands mark. Returns null if any
/// item fails to parse.
List<int>? parseScaledList(String input, int decimals) {
  final parts = input
      .split(RegExp(r'[\s,;]+'))
      .where((p) => p.isNotEmpty)
      .toList();
  final out = <int>[];
  for (final part in parts) {
    final value = parseScaled(part, decimals);
    if (value == null) return null;
    out.add(value);
  }
  return out;
}

/// Money in minor units (paise, centavos) shown with its currency sign.
String formatMoney(int minor, String symbol) {
  final text = formatScaled(minor, 2);
  final dot = text.indexOf('.');
  final whole = text.substring(0, dot);
  final grouped = whole.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ',',
  );
  return '$symbol$grouped${text.substring(dot)}';
}
