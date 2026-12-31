/// Every weasel in the app. The shapes are the same as in the website's Weasel.js.
library;

import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:path_drawing/path_drawing.dart';

import 'aqi.dart';
import 'logo_letters.dart';
import 'look.dart';

Paint _fill(Color color) => Paint()..color = color;
Paint _stroke(Color color, double width) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

final _head = parseSvgPathData(
    'M-30 -20C-14 -20 0 -8 0 2C0 12 -12 17 -30 17C-44 17 -50 8 -50 -2C-50 -13 -42 -20 -30 -20Z');

/// The head, with its nose tip at 0,0. The eyes get more tired as the air gets worse.
void paintFace(Canvas canvas, int mood, {Color body = fur, Color eye = ink}) {
  for (final x in [-39.0, -24.0]) {
    canvas.drawCircle(Offset(x, -20), 7.5, _fill(body));
    canvas.drawCircle(Offset(x, -23), 3.2, _fill(pink));
  }
  canvas.drawPath(_head, _fill(body));
  final line = _stroke(eye, 3.4);
  switch (mood) {
    case 0 || 1:
      canvas.drawCircle(const Offset(-17, -4), 3.4, _fill(eye));
    case 2:
      canvas.drawLine(const Offset(-22, -4), const Offset(-13, -4), line);
    case 3:
      canvas.drawLine(const Offset(-23, -5), const Offset(-14, -8.5), line);
      canvas.drawCircle(const Offset(-17, 0), 2.6, _fill(eye));
    default:
      canvas.drawPath(parseSvgPathData('M-22 -8l8 4-8 4'), line);
  }
  canvas.drawCircle(const Offset(-2, 1), 4.4, _fill(pink));
}

class _Painter extends CustomPainter {
  const _Painter(this.draw, this.key);
  final void Function(Canvas canvas, Size size) draw;
  final Object key; // what the picture depends on

  @override
  void paint(Canvas canvas, Size size) => draw(canvas, size);

  @override
  bool shouldRepaint(_Painter old) => old.key != key;
}

/// The mark is a weasel bent into a "w", followed by "heezel".
class Logo extends StatelessWidget {
  const Logo({super.key, this.height = 36});
  final double height;

  static final _w = parseSvgPathData('M30 42V61a14 14 0 0 0 28 0V53V61a14 14 0 0 0 28 0V38');
  static final _letters = parseSvgPathData(logoLetters);

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Semantics(
      label: 'Wheezel',
      image: true,
      child: CustomPaint(
        size: Size(height * 413 / 90, height),
        painter: _Painter((canvas, size) {
          canvas.scale(size.height / 90);
          canvas.translate(0, -16);
          canvas.save();
          canvas.translate(-3, 10);
          canvas.scale(1.08);
          canvas.drawPath(_w, _stroke(look.text, 17));
          canvas.drawLine(const Offset(86, 38), const Offset(86, 35), _stroke(pink, 17));
          canvas.translate(5, 35);
          canvas.scale(-.7, .7);
          paintFace(canvas, 0, body: look.text, eye: look.page);
          canvas.restore();
          canvas.translate(5, 0);
          canvas.drawPath(_letters, _fill(look.text));
        }, look),
      ),
    );
  }
}

/// The big weasel that carries the headline.
class Hero extends StatelessWidget {
  const Hero({super.key});

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final textSize = (width * .076).clamp(24.0, 44.0);
    final tall = textSize * 3.15 + 44;
    final headStart = width - 16 - tall * .8649;
    return Padding(
      padding: EdgeInsets.only(top: tall * .22),
      child: CustomPaint(
        painter: _Painter((canvas, size) {
          canvas.drawRect(Rect.fromLTWH(0, 0, headStart + 1, tall), _fill(fur));
          canvas.scale(tall / 37);
          canvas.translate(headStart * 37 / tall + 30, 20);
          paintFace(canvas, 3);
        }, width),
        child: SizedBox(
          height: tall,
          width: width,
          // The headline is part of the drawing, so it keeps its size.
          child: MediaQuery.withNoTextScaling(
            child: Padding(
              padding: const EdgeInsets.only(left: 16),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('The longer the\nweasel, the\nworse the air',
                style: textStyle(ink, size: textSize, weight: bold, height: 1.05)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A bar made of weasel. [share] is its part of the scale, and the nose marks the value.
class WeaselBar extends StatelessWidget {
  const WeaselBar({super.key, required this.aqi, required this.share});
  final num aqi;
  final double share;

  static final _tail = parseSvgPathData('M8 34C-12 36 -18 22 -34 22');
  static final _tip = parseSvgPathData('M-28 22.4C-30 22 -32 22 -34 22');
  static final _wheeze = parseSvgPathData('M2 8l9-5M4 16h11M2 24l9 5');

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Padding(
      padding: const EdgeInsets.only(left: 34, right: 22),
      child: CustomPaint(
        size: const Size(double.infinity, 44),
        painter: _Painter((canvas, size) {
          final scale = size.height / 60;
          canvas.scale(scale);
          final nose = max(size.width / scale * share, 69.0);
          canvas.drawPath(_tail, _stroke(fur, 13));
          canvas.drawPath(_tip, _stroke(look.tailTip, 13));
          for (final x in [7.8, 24.0, nose - 61.2, nose - 45]) {
            canvas.drawRRect(
                RRect.fromRectAndRadius(Rect.fromLTWH(x, 40, 10, 17), const Radius.circular(5)), _fill(fur));
          }
          canvas.drawRRect(
              RRect.fromRectAndRadius(Rect.fromLTWH(0, 16, nose - 21.6, 31), const Radius.circular(15.5)),
              _fill(fur));
          canvas.translate(nose, 26);
          paintFace(canvas, levelOf(aqi)!);
          if (levelOf(aqi)! >= 3) {
            canvas.translate(6, -14);
            canvas.drawPath(_wheeze, _stroke(look.text, 3));
          }
        }, (look, aqi, share)),
      ),
    );
  }
}

/// A point on the folded weasel, and the direction of the body there in radians.
typedef _Spot = ({Path path, double x, double y, double angle});

/// The long weasel on a city page: 3.4 units of body for each AQI point, folded into rows.
class LongWeasel extends StatelessWidget {
  const LongWeasel({super.key, required this.aqi});
  final num aqi;

  static const _unit = 3.4, _left = 76.0, _right = 300.0, _fold = 46.0, _row = 92.0;
  static final _tail = parseSvgPathData('M50 46C30 46 34 20 14 22');
  static final _puffs = parseSvgPathData('M8 -6l7 -4M10 1h9M8 8l7 4');

  /// Walks along the folds: a straight part, a half circle, then the next row.
  static _Spot _walk(double length) {
    final path = Path()..moveTo(50, 46);
    var x = 50.0, y = 46.0, left = length, toRight = true;
    while (true) {
      final end = toRight ? _right : _left;
      final sign = toRight ? 1 : -1;
      final straight = min(left, (end - x).abs());
      x += sign * straight;
      path.lineTo(x, y);
      left -= straight;
      if (left <= 0) return (path: path, x: x, y: y, angle: toRight ? 0 : pi);
      final turn = min(left, pi * _fold) / _fold;
      path.arcTo(Rect.fromCircle(center: Offset(end, y + _fold), radius: _fold), -pi / 2, sign * turn, false);
      left -= turn * _fold;
      if (left <= 0) {
        return (
          path: path,
          x: end + sign * _fold * sin(turn),
          y: y + _fold - _fold * cos(turn),
          angle: toRight ? turn : pi - turn,
        );
      }
      y += _row;
      toRight = !toRight;
    }
  }

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final length = max(aqi * _unit, 100.0);
    final nose = _walk(length), neck = _walk(length - 62);
    final height = nose.y + 46;
    return ExcludeSemantics(
      child: AspectRatio(
        aspectRatio: 390 / height,
        child: CustomPaint(
          painter: _Painter((canvas, size) {
            canvas.scale(size.width / 390);
            canvas.drawPath(_tail, _stroke(fur, 17));
            canvas.drawLine(const Offset(18, 22), const Offset(14, 22), _stroke(look.tailTip, 17));
            canvas.drawPath(neck.path, _stroke(fur, 46));
            for (final level in levels) {
              if (level.to * _unit >= length - 95) break;
              final spot = _walk(level.to * _unit);
              final text = TextPainter(
                text: TextSpan(text: '${level.to}', style: textStyle(ink, size: 15, weight: bold, height: 1)),
                textDirection: TextDirection.ltr,
              )..layout();
              text.paint(canvas, Offset(spot.x - text.width / 2, spot.y - text.height / 2));
            }
            canvas.translate(nose.x, nose.y);
            canvas.rotate(nose.angle);
            canvas.scale(1.5, nose.angle > pi / 2 ? -1.5 : 1.5); // never upside down
            canvas.translate(0, -2);
            paintFace(canvas, levelOf(aqi)!);
            if (levelOf(aqi)! >= 3) canvas.drawPath(_puffs, _stroke(look.text, 3));
          }, (look, aqi)),
        ),
      ),
    );
  }
}
