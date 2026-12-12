import 'dart:math' as math;

/// Computes readable intervals and labels for document rulers.
abstract final class RulerScale {
  /// Minimum visual distance between labelled ruler ticks.
  static const double minimumMajorScreenInterval = 56;

  /// Returns a `1`, `2`, or `5 × 10ⁿ` interval no smaller than [minimum].
  static double niceStep(double minimum) {
    if (!minimum.isFinite || minimum <= 0) {
      return 1;
    }
    final double magnitude = math.pow(10, (math.log(minimum) / math.ln10).floor()).toDouble();
    for (final double multiplier in const [1, 2, 5, 10]) {
      final double candidate = magnitude * multiplier;
      if (candidate >= minimum) {
        return candidate;
      }
    }
    return magnitude * 10;
  }

  /// Returns the number of visible minor intervals within one major interval.
  static int subdivisions(double majorScreenStep) => majorScreenStep >= 100 ? 10 : 5;

  /// Formats [value] with enough precision to distinguish [step] increments.
  static String format(double value, double step) {
    final int fractionDigits = step >= 1 ? 0 : (-math.log(step) / math.ln10).ceil().clamp(0, 4);
    final String formatted = value.abs() < step * 1e-6 ? 0.toStringAsFixed(fractionDigits) : value.toStringAsFixed(fractionDigits);
    if (!formatted.contains('.')) {
      return formatted;
    }
    return formatted.replaceFirst(RegExp(r'\.?0+$'), '');
  }
}
