import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/widgets.dart';

import '../platform/clock_platform.dart';
import 'face_layout.dart';
import 'seven_segment.dart';
import 'time_format.dart';

/// The time plus the notification, date, next-alarm and battery line, as
/// large as [ClockFace]'s constraints allow.
class ClockFace extends StatelessWidget {
  const ClockFace({
    super.key,
    required this.now,
    required this.use24h,
    required this.color,
    required this.showSeconds,
    required this.showDate,
    required this.lineAtEdge,
    this.lineOnTop = false,
    this.notifications,
    this.alarm,
    this.battery,
  });

  final DateTime now;
  final bool use24h;
  final Color color;
  final bool showSeconds;
  final bool showDate;

  /// Puts the line at the edge of the face, the same size and in the same
  /// place whatever the size of the time, instead of right next to the time.
  final bool lineAtEdge;

  /// Puts the line above the time instead of below it.
  final bool lineOnTop;

  /// The notification icons, as PNG masks drawn in [color]. Null hides them;
  /// empty keeps their line, so the time does not change size as they come
  /// and go.
  final List<Uint8List>? notifications;

  /// The next alarm, already formatted; null hides it.
  final String? alarm;

  /// Null hides the battery.
  final Battery? battery;

  @override
  Widget build(BuildContext context) {
    final battery = this.battery;
    final notifications = this.notifications;
    return LayoutBuilder(builder: (context, constraints) {
      FaceLayout fit({required bool seconds}) => fitFace(
            constraints.biggest,
            seconds: seconds,
            period: !use24h,
            date: showDate,
            alarm: alarm != null,
            battery: battery != null,
            notifications: notifications != null,
          );
      final layout = fit(seconds: showSeconds);
      // Seconds make the time smaller, but not a line at the edge.
      final line = lineAtEdge ? fit(seconds: false) : layout;
      final lineHeight = line.digitHeight * Units.secondaryLine;
      final fontSize = line.secondaryFontSize;
      final date = showDate ? dateLabel(now) : null;
      final style = TextStyle(color: color, fontSize: fontSize, height: 1, fontWeight: FontWeight.w500);
      final hasTail = [date, alarm].nonNulls.any((s) => s.contains(RegExp('[gpy]')));
      final groups = [
        if (notifications != null && notifications.isNotEmpty)
          [
            for (final (i, png) in notifications.indexed) ...[
              if (i > 0) SizedBox(width: fontSize * 0.3),
              Image.memory(
                png,
                width: fontSize,
                height: fontSize,
                color: color,
                colorBlendMode: BlendMode.srcIn,
                filterQuality: FilterQuality.medium,
                gaplessPlayback: true,
              ),
            ],
          ],
        if (date != null) [Text(date, style: style)],
        if (alarm != null)
          [
            CustomPaint(size: Size.square(fontSize), painter: BellPainter(color)),
            SizedBox(width: fontSize * 0.3),
            Text(alarm!, style: style),
          ],
        if (battery != null)
          [CustomPaint(size: Size(fontSize * 1.85, fontSize * 0.85), painter: BatteryPainter(battery, color))],
      ];

      // With the line at the edge, the time sits halfway between the line and
      // the far edge, but no closer to the line than usual.
      var far = 0.0;
      var gap = line.secondaryGap;
      if (lineAtEdge && layout.hasSecondary) {
        final space = constraints.maxHeight - layout.digitHeight - lineHeight;
        gap = math.max(gap, space / 2);
        far = math.max(0, space - gap);
      }

      final time = CustomPaint(
        size: layout.timeSize,
        painter: TimePainter(
          time: clockTime(now, use24h: use24h),
          layout: layout,
          color: color,
          showSeconds: showSeconds,
        ),
      );
      final lineBox = SizedBox(
        // No wider than the time, clear of the screen's rounded corners.
        width: line.timeSize.width,
        height: lineHeight,
        child: OverflowBox(
          minHeight: fontSize,
          maxHeight: fontSize,
          // The text's box hangs a little below the line. It is lifted
          // when a letter's tail, as in "Sep", would hang there too.
          alignment: hasTail ? Alignment.bottomCenter : Alignment.topCenter,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: MediaQuery.withNoTextScaling(
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                for (final (i, group) in groups.indexed) ...[
                  if (i > 0) SizedBox(width: fontSize * 1.2),
                  ...group,
                ],
              ]),
            ),
          ),
        ),
      );

      return Column(
        mainAxisSize: MainAxisSize.min,
        children: lineOnTop
            ? [if (layout.hasSecondary) ...[lineBox, SizedBox(height: gap)], time, SizedBox(height: far)]
            : [SizedBox(height: far), time, if (layout.hasSecondary) ...[SizedBox(height: gap), lineBox]],
      );
    });
  }
}

class BellPainter extends CustomPainter {
  const BellPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final paint = Paint()..color = color;
    canvas.drawPath(
      Path()
        ..moveTo(s * 0.14, s * 0.76)
        ..quadraticBezierTo(s * 0.26, s * 0.66, s * 0.26, s * 0.46)
        ..cubicTo(s * 0.26, s * 0.18, s * 0.38, s * 0.1, s * 0.5, s * 0.1)
        ..cubicTo(s * 0.62, s * 0.1, s * 0.74, s * 0.18, s * 0.74, s * 0.46)
        ..quadraticBezierTo(s * 0.74, s * 0.66, s * 0.86, s * 0.76)
        ..close(),
      paint,
    );
    canvas.drawCircle(Offset(s * 0.5, s * 0.86), s * 0.09, paint);
  }

  @override
  bool shouldRepaint(BellPainter old) => old.color != color;
}

/// A battery that fills with the charge, with a lightning bolt over it while
/// a charger is connected.
class BatteryPainter extends CustomPainter {
  const BatteryPainter(this.battery, this.color);

  final Battery battery;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height;
    final stroke = h * 0.1;
    final nub = h * 0.14;
    final paint = Paint()..color = color;
    final body = Rect.fromLTRB(stroke / 2, stroke / 2, size.width - nub - stroke / 2, h - stroke / 2);
    // On a layer, so the bolt's outline can be cut out of whatever is under it.
    canvas.saveLayer(Offset.zero & size, Paint());
    canvas.drawRRect(
      RRect.fromRectAndRadius(body, Radius.circular(h * 0.22)),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        Rect.fromLTWH(size.width - nub, h * 0.3, nub, h * 0.4),
        topRight: Radius.circular(nub / 2),
        bottomRight: Radius.circular(nub / 2),
      ),
      paint,
    );
    // The fill sits a stroke's width inside the outline.
    final inner = body.deflate(stroke * 1.5);
    final charge = (battery.percent / 100).clamp(0.0, 1.0);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(inner.left, inner.top, inner.width * charge, inner.height),
        Radius.circular(h * 0.08),
      ),
      paint,
    );
    if (battery.charging) {
      final bolt = _bolt(Rect.fromCenter(center: body.center, width: h * 0.56, height: h * 0.8));
      canvas.drawPath(
        bolt,
        Paint()
          ..blendMode = BlendMode.clear
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke * 2
          ..strokeJoin = StrokeJoin.round,
      );
      canvas.drawPath(bolt, paint);
    }
    canvas.restore();
  }

  static Path _bolt(Rect r) {
    Offset p(double x, double y) => Offset(r.left + r.width * x, r.top + r.height * y);
    return Path()..addPolygon([p(0.62, 0), p(0.05, 0.58), p(0.45, 0.58), p(0.35, 1), p(0.95, 0.4), p(0.55, 0.4)], true);
  }

  @override
  bool shouldRepaint(BatteryPainter old) => old.battery != battery || old.color != color;
}

/// Burn-in protection: the face drifts around a small circle, one step a
/// minute, a full lap an hour.
const burnInRadius = 3.0;

Offset burnInOffset(DateTime t) {
  final angle = 2 * math.pi * (t.minute / 60);
  return Offset(burnInRadius * math.cos(angle), burnInRadius * math.sin(angle));
}
