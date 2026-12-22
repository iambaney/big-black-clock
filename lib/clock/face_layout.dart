import 'dart:math' as math;
import 'dart:ui';

/// Proportions of the time block, in multiples of the digit height.
abstract final class Units {
  static const digitWidth = 0.5;
  static const digitGap = 0.1;
  static const stroke = 0.12;
  static const colonWidth = 0.28;

  /// Seconds digits relative to the main digits.
  static const smallScale = 0.3;
  static const sideGap = 0.1;

  /// A 1 lights only the right edge of its slot, leaving this much blank on
  /// the left. In 12-hour time a two-digit hour always starts with a 1, and
  /// AM/PM fits in that blank, so 12-hour digits are as big as 24-hour ones.
  static const oneBlank = digitWidth - stroke;
  static const periodWidth = oneBlank - sideGap;

  /// AM/PM in Roboto Bold at this size is just under [periodWidth] wide.
  static const periodFont = 0.18;

  static const secondaryGap = 0.04;
  static const secondaryFont = 0.15;

  /// The line ends where the bell and battery do, not at the bottom of the
  /// text's box, so the margin below it matches the one above the digits.
  static const secondaryLine = secondaryFont * 0.95;

  static const pairWidth = 2 * digitWidth + digitGap;
  static const smallPairWidth = pairWidth * smallScale;
}

class FaceLayout {
  const FaceLayout({
    required this.digitHeight,
    required this.timeSize,
    required this.sideColumnWidth,
    required this.hasSecondary,
  });

  final double digitHeight;

  /// Size of the painted time block, including the side column.
  final Size timeSize;

  /// Width of the column beside the minutes that holds seconds and AM/PM, in
  /// pixels; zero when neither is shown.
  final double sideColumnWidth;

  /// Whether the notification, date, alarm and battery line is shown.
  final bool hasSecondary;

  double get secondaryFontSize => digitHeight * Units.secondaryFont;
  double get secondaryGap => digitHeight * Units.secondaryGap;
  double get secondaryHeight => hasSecondary ? digitHeight * (Units.secondaryGap + Units.secondaryLine) : 0;

  // Value equality lets the face skip repainting when nothing it shows changed.
  @override
  bool operator ==(Object other) =>
      other is FaceLayout &&
      other.digitHeight == digitHeight &&
      other.timeSize == timeSize &&
      other.sideColumnWidth == sideColumnWidth &&
      other.hasSecondary == hasSecondary;

  @override
  int get hashCode => Object.hash(digitHeight, timeSize, sideColumnWidth, hasSecondary);
}

/// The digit height that makes the time, always on one line, as large as
/// possible inside [area] with the notification, date, alarm and battery line
/// (if any) beside it.
/// Sizes come from the widest possible time, so the result does not change
/// from minute to minute. AM/PM takes no extra width (see [Units.oneBlank]),
/// so the digits are the same size in 12-hour and 24-hour time.
FaceLayout fitFace(
  Size area, {
  required bool seconds,
  required bool period,
  required bool date,
  required bool alarm,
  required bool battery,
  required bool notifications,
}) {
  final side = seconds
      ? Units.sideGap + Units.smallPairWidth
      : period
          ? Units.sideGap + Units.periodWidth
          : 0.0;
  final hasSecondary = date || alarm || battery || notifications;
  final width = 2 * Units.pairWidth + Units.colonWidth + (seconds ? side : 0);
  final height = 1 + (hasSecondary ? Units.secondaryGap + Units.secondaryLine : 0);
  final h = math.min(area.width / width, area.height / height);
  return FaceLayout(
    digitHeight: h,
    timeSize: Size(width * h, h),
    sideColumnWidth: side * h,
    hasSecondary: hasSecondary,
  );
}
