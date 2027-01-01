// All values here are made-up sample data, not real readings.
import 'dart:convert';

import 'package:flutter/foundation.dart' show Key;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Material, MaterialApp;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wheezel/aqi.dart';
import 'package:wheezel/data.dart';
import 'package:wheezel/look.dart';
import 'package:wheezel/main.dart';
import 'package:wheezel/parts.dart';
import 'package:wheezel/phone.dart';
import 'package:wheezel/search.dart';
import 'package:wheezel/stations_page.dart';

final _now = DateTime.now().toUtc().toIso8601String();
Json _city(String slug, String name, num? aqi) =>
    {'slug': slug, 'city': name, 'state': 'Sample state', 'aqi': aqi, 'lat': 20.0, 'lon': 77.0};

final _files = <String, Json>{
  'home.json': {
    'latest': _now,
    'cities': [_city('delhi', 'Delhi', 261), _city('mumbai', 'Mumbai', 80), _city('bengaluru', 'Bengaluru', 40), _city('pune', 'Pune', null)],
  },
  for (final (slug, name, aqi) in [('delhi', 'Delhi', 487), ('mumbai', 'Mumbai', 80), ('bengaluru', 'Bengaluru', null)])
    'city/$slug.json': {
      ..._city(slug, name, aqi),
      'latest': _now, 'first': _now, 'main': 'PM2.5', 'used': 2, 'total': 3,
      'pollutants': [['PM2.5', aqi, 10, 500, 2], ['CO', null, null, null, 0]],
      'hours': [for (var i = 0; i < 24; i++) [_now, i % 3 == 0 ? aqi : null]],
      'days': [for (var i = 1; i <= 30; i++) ['2026-12-${'$i'.padLeft(2, '0')}', i > 20 ? aqi : null]],
    },
  'stations.json': {
    'latest': _now, 'weekStart': _now,
    'stations': [
      {
        'id': 'a', 'name': 'Sample station A', 'city': 'Delhi', 'slug': 'delhi', 'score': 95, 'label': 'Reliable',
        'expected': 10, 'missing': 0, 'stuck': 0, 'jump': 1, 'far': true, 'week': 'rms-fj' * 28,
      },
    ],
  },
};

void main() {
  // Tests use a stand-in font with very wide letters unless the real one is loaded.
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final font = FontLoader('Fredoka');
    for (final weight in [400, 500, 600]) {
      font.addFont(rootBundle.load('assets/fonts/Fredoka-$weight.ttf'));
    }
    await font.load();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    download = (file) async => jsonEncode(_files[file]!);
    refresh();
  });

  test('levels follow CPCB’s limits', () {
    expect([0, 50, 51, 200, 201, 400, 401, 600].map(levelName),
        ['Good', 'Good', 'Satisfactory', 'Moderate', 'Poor', 'Very poor', 'Severe', 'Severe']);
    expect(levelName(null), 'No data');
  });

  test('a later version is found by number, not by letter', () {
    expect(isNewer('1.10.0', than: '1.9.3'), isTrue);
    expect(isNewer('1.5.7', than: '1.5.7'), isFalse);
    expect(isNewer('1.5.7', than: '1.6.0'), isFalse);
    expect(isNewer('1.5.7', than: 'dev'), isFalse);
  });

  testWidgets('an older app offers the newest one', (tester) async {
    download = (file) async => '{"version":"1.5.9"}';
    Future<void> open(String current) => tester.runAsync(() async {
          await tester.pumpWidget(MaterialApp(
            home: Look(palette: lightPalette, child: Material(child: UpdateNotice(key: Key(current), current: current))),
          ));
          await Future<void>.delayed(const Duration(milliseconds: 200));
        });
    await open('1.5.8');
    await tester.pump();
    expect(find.text('Version 1.5.9 is ready'), findsOneWidget);
    await open('1.5.9');
    await tester.pump();
    expect(find.textContaining('is ready'), findsNothing);
  });

  test('times are shown in IST', () {
    expect(moment(toIst('2026-12-31T16:30:00Z')), '31 Dec 2026, 10:00 pm IST');
    expect(moment(toIst('2026-12-31T19:00:00Z')), '1 Jan 2027, 12:30 am IST');
  });

  test('search puts names that start with the text first', () {
    final cities = [for (final name in ['Kanpur', 'Pune', 'Puri']) City({'slug': name, 'city': name})];
    expect(findCities(cities, 'pu').map((city) => city.name), ['Pune', 'Puri', 'Kanpur']);
  });

  test('the nearest city has an AQI and is within 100 km', () {
    City at(String name, num? aqi, num lat, num lon) => City({'slug': name, 'city': name, 'aqi': aqi, 'lat': lat, 'lon': lon});
    final cities = [at('Mumbai', 80, 19.08, 72.88), at('Thane', null, 19.2, 72.97), at('Pune', 90, 18.52, 73.86)];
    expect(nearestCity(cities, 19.19, 72.96)?.name, 'Mumbai'); // Thane is nearer, but has no AQI
    expect(nearestCity(cities, 28.6, 77.2), isNull);
    expect(kilometres(19.08, 72.88, 18.52, 73.86), closeTo(120, 5));
  });

  test('a 3-hour square shows the worst hour', () => expect(weekBlocks('rrsrff---'), ['s', 'r', '-']));

  // Files are read and written in real time, but the app rebuilds in test time. Loading
  // takes several steps, so take turns between the two.
  Future<void> settle(WidgetTester tester) async {
    for (var turn = 0; turn < 20; turn++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  for (final (width, textScale) in [(320.0, 1.0), (320.0, 2.0), (412.0, 1.0), (900.0, 1.0)]) {
    testWidgets('every page fits a screen $width wide with text at $textScale', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      tester.view.physicalSize = Size(width, 6000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const WheezelApp());
      await settle(tester);
      expect(find.text('Worst cities'), findsOneWidget);

      await tester.tap(find.text('Delhi').first);
      await settle(tester);
      expect(find.text('Main pollutant'), findsOneWidget);
      expect(find.text('Severe'), findsWidgets);

      await tester.tap(find.text('Compare this city'));
      await settle(tester);
      expect(find.text('Compare cities'), findsOneWidget);
      expect(find.text('Bengaluru has no AQI right now.'), findsOneWidget);

      await tester.tap(find.text('Stations'));
      await settle(tester);
      expect(find.text('Sample station A'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the widget city offers three backgrounds', (tester) async {
    final asked = <Object?>[];
    const phone = MethodChannel('wheezel/phone');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(phone, (call) async {
      if (call.method == 'setWidgetStyle') asked.add(call.arguments);
      return switch (call.method) {
        'savedCity' => {'slug': 'delhi', 'name': 'Delhi', 'state': 'Sample state', 'follow': false},
        'widgetStyle' => 'CLEAR',
        _ => null,
      };
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(phone, null));
    tester.view.physicalSize = const Size(320, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const WheezelApp());
    await settle(tester);
    await tester.tap(find.text('Delhi').first);
    await settle(tester);
    await tester.tap(find.text('Tinted'));
    await settle(tester);
    expect(asked, ['TINTED']);
  });

  testWidgets('without a connection or a saved copy, it says so', (tester) async {
    download = (_) async => throw Exception('offline');
    await tester.runAsync(clearSavedCopies);
    refresh();
    await tester.pumpWidget(const WheezelApp());
    await settle(tester);
    expect(find.text('The data did not load'), findsOneWidget);
  });
}
