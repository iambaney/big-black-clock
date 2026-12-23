import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Panel colors: black, faintly tinted by the clock color, with dim white
/// text. Readable, but not a bright sheet at night.
({Color fg, Color bg}) panelColors(HSVColor clock) =>
    (fg: const Color(0xFFC0C0C0), bg: Color.lerp(const Color(0xFF000000), clock.toColor(), 0.08)!);

class Toggle extends StatelessWidget {
  const Toggle({super.key, required this.value, required this.fg, required this.bg});

  final bool value;
  final Color fg;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      width: 44,
      height: 24,
      padding: const EdgeInsets.all(3),
      alignment: value ? Alignment.centerRight : Alignment.centerLeft,
      decoration: BoxDecoration(
        color: value ? fg : null,
        border: Border.all(color: fg, width: 1.5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Container(
        width: 15,
        height: 15,
        decoration: BoxDecoration(color: value ? bg : fg, shape: BoxShape.circle),
      ),
    );
  }
}

/// A horizontal slider over a gradient track. Reports 0..1.
class TrackSlider extends StatelessWidget {
  const TrackSlider({
    super.key,
    required this.value,
    required this.onChanged,
    required this.track,
    required this.thumb,
    required this.ring,
  });

  final double value;

  /// Null makes the slider a read-only meter, drawn faded.
  final ValueChanged<double>? onChanged;

  final List<Color> track;
  final Color thumb;
  final Color ring;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final width = constraints.maxWidth;
      final paint = CustomPaint(
        size: Size(width, 36),
        painter: _TrackPainter(value.clamp(0.0, 1.0), track, thumb, ring),
      );
      final onChanged = this.onChanged;
      if (onChanged == null) return Opacity(opacity: 0.45, child: paint);
      void at(double dx) => onChanged(((dx - _inset) / (width - 2 * _inset)).clamp(0.0, 1.0));
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (d) => at(d.localPosition.dx),
        onHorizontalDragStart: (d) => at(d.localPosition.dx),
        onHorizontalDragUpdate: (d) => at(d.localPosition.dx),
        child: paint,
      );
    });
  }
}

const _inset = 12.0;

class _TrackPainter extends CustomPainter {
  _TrackPainter(this.value, this.track, this.thumb, this.ring);

  final double value;
  final List<Color> track;
  final Color thumb;
  final Color ring;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final rect = Rect.fromLTRB(_inset, y - 4, size.width - _inset, y + 4);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(4)),
      Paint()..shader = LinearGradient(colors: track).createShader(rect),
    );
    final x = _inset + value * (size.width - 2 * _inset);
    canvas.drawCircle(Offset(x, y), 10, Paint()..color = thumb);
    canvas.drawCircle(
      Offset(x, y),
      10,
      Paint()
        ..color = ring
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_TrackPainter old) =>
      old.value != value || old.thumb != thumb || old.ring != ring || !listEquals(old.track, track);
}

class HsvEditor extends StatelessWidget {
  const HsvEditor({super.key, required this.color, required this.onChanged, required this.ring});

  final HSVColor color;
  final ValueChanged<HSVColor> onChanged;
  final Color ring;

  @override
  Widget build(BuildContext context) {
    final c = color;
    final thumb = c.toColor();
    // Tracks are drawn bright enough to see even when the color is near black.
    final visibleValue = math.max(c.value, 0.6);
    return Column(children: [
      TrackSlider(
        value: c.hue / 360,
        onChanged: (v) => onChanged(c.withHue(v * 360)),
        track: [for (var h = 0; h <= 360; h += 60) HSVColor.fromAHSV(1, h.toDouble(), 1, 1).toColor()],
        thumb: thumb,
        ring: ring,
      ),
      TrackSlider(
        value: c.saturation,
        onChanged: (v) => onChanged(c.withSaturation(v)),
        track: [c.withSaturation(0).withValue(visibleValue).toColor(), c.withSaturation(1).withValue(visibleValue).toColor()],
        thumb: thumb,
        ring: ring,
      ),
      TrackSlider(
        value: c.value,
        onChanged: (v) => onChanged(c.withValue(v)),
        track: [const Color(0xFF000000), c.withValue(1).toColor()],
        thumb: thumb,
        ring: ring,
      ),
    ]);
  }
}

String hex(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
