library;

import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:path_drawing/path_drawing.dart';

import 'aqi.dart';
import 'data.dart';
import 'look.dart';
import 'shell.dart';

enum _Side { right, above, below }

/// Only large, well spread cities get a label, so labels do not cover each other.
const _pins = {
  'srinagar': _Side.right, 'delhi': _Side.right, 'shillong': _Side.above, 'kolkata': _Side.below,
  'ahmedabad': _Side.right, 'mumbai': _Side.right, 'chennai': _Side.right, 'thiruvananthapuram': _Side.right,
};

/// The website's map file: outlines, and the numbers that turn longitude and latitude into x and y.
class MapShape {
  MapShape(Json json)
      : land = parseSvgPathData(json['land']),
        borders = parseSvgPathData(json['borders']),
        islands = [for (final spot in json['islands']) Offset((spot[0] as num).toDouble(), (spot[1] as num).toDouble())],
        width = (json['width'] as num).toDouble(),
        height = (json['height'] as num).toDouble(),
        _lon = json['lon'],
        _lat = json['lat'];
  final Path land, borders;
  final List<Offset> islands;
  final double width, height;
  final List _lon, _lat;

  Offset at(num lat, num lon) =>
      Offset((lon * _lon[0] + _lon[1]).toDouble(), (lat * _lat[0] + _lat[1]).toDouble());

  static Future<MapShape>? _once;
  static Future<MapShape> load() =>
      _once ??= rootBundle.loadString('assets/map.json').then((text) => MapShape(jsonDecode(text)));
}

class IndiaMap extends StatelessWidget {
  const IndiaMap({super.key, required this.cities});
  final List<City> cities;

  @override
  Widget build(BuildContext context) => AspectRatio(
        aspectRatio: 1000 / 1120,
        child: FutureBuilder(
          future: MapShape.load(),
          builder: (context, snapshot) {
            final shape = snapshot.data;
            if (shape == null) return const SizedBox.expand();
            return LayoutBuilder(builder: (context, box) {
              final scale = box.maxWidth / shape.width;
              return Stack(clipBehavior: Clip.none, children: [
                Positioned.fill(child: CustomPaint(painter: _MapPainter(shape, Look.of(context)))),
                for (final city in cities)
                  if (_pins.containsKey(city.slug) && city.lat != null)
                    ..._pin(context, city, shape.at(city.lat!, city.lon!) * scale),
              ]);
            });
          },
        ),
      );

  List<Widget> _pin(BuildContext context, City city, Offset at) {
    final look = Look.of(context);
    final side = _pins[city.slug]!;
    final (move, shift) = switch (side) {
      _Side.right => (const Offset(10, 0), const Offset(0, -.5)),
      _Side.above => (const Offset(0, -10), const Offset(-.5, -1)),
      _Side.below => (const Offset(0, 10), const Offset(-.5, 0)),
    };
    return [
      Positioned(
        left: at.dx - 7,
        top: at.dy - 7,
        child: Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            color: look.level(levelOf(city.aqi)),
            shape: BoxShape.circle,
            border: Border.all(color: look.card, width: 2),
          ),
        ),
      ),
      Positioned(
        left: at.dx + move.dx,
        top: at.dy + move.dy,
        child: FractionalTranslation(
          translation: shift,
          child: GestureDetector(
            onTap: () => Shell.of(context).openCity(city.slug, city.name, city.state),
            child: DecoratedBox(
              decoration: BoxDecoration(color: look.card, borderRadius: BorderRadius.circular(10)),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                child: MediaQuery.withNoTextScaling(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(city.name, style: textStyle(look.soft, size: 14, height: 1.15)),
                  Text(city.aqi == null ? 'No data' : '${city.aqi} ${levelName(city.aqi)}',
                      style: textStyle(look.text, size: 13, weight: bold, height: 1.2)),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    ];
  }
}

class _MapPainter extends CustomPainter {
  const _MapPainter(this.shape, this.look);
  final MapShape shape;
  final Palette look;

  @override
  void paint(ui.Canvas canvas, ui.Size size) {
    canvas.scale(size.width / shape.width);
    final land = Paint()..color = look.land;
    canvas.drawPath(shape.land, land);
    for (final island in shape.islands) {
      canvas.drawCircle(island, 4, land);
    }
    canvas.drawPath(
      shape.borders,
      Paint()
        ..color = look.borders
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 3,
    );
  }

  @override
  bool shouldRepaint(_MapPainter old) => old.look != look;
}
