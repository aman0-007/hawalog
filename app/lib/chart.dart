library;

import 'dart:math';

import 'package:flutter/widgets.dart';

import 'aqi.dart';
import 'look.dart';

class Reading {
  const Reading(this.time, this.aqi);
  final DateTime time;
  final num? aqi;
}

List<Reading> readings(List rows) => [for (final row in rows) Reading(toIst(row[0]), row[1])];

/// Days come as plain dates ("2026-12-31"), so they must not be moved to another time zone.
List<Reading> dayReadings(List rows) => [for (final row in rows) Reading(DateTime.parse(row[0]), row[1])];

/// Standing weasels: one for each reading, and taller means worse air. The newest is pink.
/// Touch the chart to read any of them.
class WeaselChart extends StatefulWidget {
  const WeaselChart({super.key, required this.points, required this.byDay, this.height = 260, required this.title});
  final List<Reading> points;
  final bool byDay;
  final double height;
  final String title;

  @override
  State<WeaselChart> createState() => _WeaselChartState();
}

class _WeaselChartState extends State<WeaselChart> {
  int? _picked;

  void _pick(double x, double width) {
    final slot = (width - _ChartPainter.left - _ChartPainter.right) / widget.points.length;
    final index = ((x - _ChartPainter.left) / slot).floor().clamp(0, widget.points.length - 1);
    // Go to the nearest reading, so a gap is never a dead spot.
    final known = [for (final (i, point) in widget.points.indexed) if (point.aqi != null) i];
    if (known.isEmpty) return;
    final nearest = known.reduce((a, b) => (a - index).abs() <= (b - index).abs() ? a : b);
    setState(() => _picked = nearest);
  }

  @override
  Widget build(BuildContext context) {
    final known = widget.points.where((point) => point.aqi != null);
    String when(Reading point) => widget.byDay ? dayText(point.time) : '${dayText(point.time)}, ${clock(point.time)}';
    return Semantics(
      label: '${widget.title}. ${known.map((p) => '${when(p)}: ${p.aqi} ${levelName(p.aqi)}').join('. ')}',
      child: LayoutBuilder(
        builder: (context, box) => GestureDetector(
          onTapDown: (touch) => _pick(touch.localPosition.dx, box.maxWidth),
          onHorizontalDragUpdate: (touch) => _pick(touch.localPosition.dx, box.maxWidth),
          child: CustomPaint(
            size: Size(box.maxWidth, widget.height),
            painter: _ChartPainter(widget.points, widget.byDay, _picked, Look.of(context)),
          ),
        ),
      ),
    );
  }
}

class _ChartPainter extends CustomPainter {
  const _ChartPainter(this.points, this.byDay, this.picked, this.look);
  final List<Reading> points;
  final bool byDay;
  final int? picked;
  final Palette look;

  static const left = 34.0, right = 8.0;

  void _text(Canvas canvas, String text, Offset at, {double align = 0, Color? color, FontWeight weight = FontWeight.w400, double size = 13, double? limit}) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: textStyle(color ?? look.soft, size: size, weight: weight, height: 1.2)),
      textDirection: TextDirection.ltr,
    )..layout();
    var x = at.dx - painter.width * align;
    if (limit != null) x = x.clamp(left, max(left, limit - painter.width));
    painter.paint(canvas, Offset(x, at.dy - painter.height / 2));
  }

  @override
  void paint(Canvas canvas, Size size) {
    const top = 34.0;
    final bottom = size.height - 24;
    double y(num aqi) => bottom - (bottom - top) * min(aqi, 500) / 500;
    final slot = (size.width - left - right) / points.length;
    double x(int index) => left + slot * (index + .5);

    for (var mark = 0; mark <= 500; mark += size.height < 200 ? 200 : 100) {
      canvas.drawLine(Offset(left, y(mark)), Offset(size.width - right, y(mark)),
          Paint()..color = mark == 0 ? look.soft : look.line);
      _text(canvas, '$mark', Offset(left - 8, y(mark)), align: 1);
    }
    String name(int i) => byDay ? dayText(points[i].time) : clock(points[i].time);
    final last = points.length - 1;
    _text(canvas, name(0), Offset(left, bottom + 14));
    _text(canvas, name(last ~/ 2), Offset(x(last ~/ 2), bottom + 14), align: .5);
    _text(canvas, name(last), Offset(size.width - right, bottom + 14), align: 1);

    final known = [for (final (i, point) in points.indexed) if (point.aqi != null) i];
    if (known.isEmpty) return;
    // With gaps between readings there is room for wider weasels, but they must not overlap.
    var gap = byDay ? 1 : 3;
    for (var i = 1; i < known.length; i++) {
      gap = min(gap, known[i] - known[i - 1]);
    }
    final width = min(slot * gap * .82, 24.0);
    for (final (i, point) in points.indexed) {
      if (point.aqi != null) {
        _weasel(canvas, x(i), y(point.aqi!), bottom, width, i == known.last ? pink : fur);
      } else if (byDay) {
        canvas.drawRect(Rect.fromLTWH(x(i) - slot * .3, bottom - 5, slot * .6, 2), Paint()..color = look.soft);
      }
    }
    final shown = picked != null && picked! < points.length && points[picked!].aqi != null ? picked! : known.last;
    final aqi = points[shown].aqi!;
    final when = shown == known.last && picked == null ? '' : ', ${name(shown)}';
    _text(canvas, '$aqi ${levelName(aqi)}$when', Offset(x(shown), y(aqi) - 17),
        align: .5, color: look.text, weight: bold, size: 14, limit: size.width - right);
  }

  /// A round-topped bar with two ears and two eyes.
  void _weasel(Canvas canvas, double x, double top, double bottom, double width, Color color) {
    final half = Radius.circular(width / 2);
    final body = Paint()..color = color;
    canvas.drawRRect(
        RRect.fromRectAndCorners(Rect.fromLTRB(x - width / 2, min(top, bottom - width / 2), x + width / 2, bottom), topLeft: half, topRight: half),
        body);
    for (final side in [-1, 1]) {
      if (width >= 5) canvas.drawCircle(Offset(x + side * width * .3, top + width * .1), width * .2, body);
      if (width >= 8) canvas.drawCircle(Offset(x + side * width * .17, top + width * .6), width * .08, Paint()..color = ink);
    }
  }

  @override
  bool shouldRepaint(_ChartPainter old) =>
      old.points != points || old.picked != picked || old.look != look;
}
