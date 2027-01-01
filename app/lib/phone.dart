/// Talks to the Android side: the home-screen widget and the phone's location.
/// The location stays on the phone. It is only compared with the list of cities.
library;

import 'dart:math';

import 'package:flutter/services.dart';

import 'data.dart';

const _phone = MethodChannel('wheezel/phone');

typedef Place = ({String slug, String name, String state});

Place _place(Map map) => (slug: map['slug'], name: map['name'], state: map['state']);

/// Null when something is missing, for example in tests or on another kind of device.
Future<T?> _ask<T>(String question, [Object? details]) async {
  try {
    return await _phone.invokeMethod<T>(question, details);
  } on MissingPluginException {
    return null;
  }
}

class MyCity {
  const MyCity(this.place, {required this.follow});
  final Place place;
  final bool follow; // true: changes with the phone's location
}

Future<MyCity?> savedCity() async {
  final map = await _ask<Map>('savedCity');
  return map == null ? null : MyCity(_place(map), follow: map['follow']);
}

Future<void> saveCity(Place place, {required bool follow}) => _ask('saveCity', {
      'slug': place.slug, 'name': place.name, 'state': place.state, 'follow': follow, 'address': dataAddress,
    });

/// Whether the widget may change its city while the app is closed.
Future<bool> followsAlways() async => await _ask<bool>('followsAlways') ?? false;

/// Opens Android's own question. True when the person chose "Allow all the time".
Future<bool> allowAlways() async => await _ask<bool>('allowAlways') ?? false;

/// What is behind the widget. The names match WidgetStyle in Kotlin.
enum WidgetStyle { clear, tinted, solid }

Future<WidgetStyle> widgetStyle() async {
  final name = await _ask<String>('widgetStyle');
  return WidgetStyle.values.firstWhere((style) => style.name.toUpperCase() == name, orElse: () => WidgetStyle.clear);
}

Future<void> setWidgetStyle(WidgetStyle style) => _ask('setWidgetStyle', style.name.toUpperCase());

Future<void> refreshWidget() => _ask('refreshWidget');

/// "there", "asked" or "by hand".
Future<String?> addWidget() => _ask<String>('addWidget');

/// The city of the widget that opened the app, if a widget did.
Future<Place?> openedCity() async {
  final map = await _ask<Map>('openedCity');
  return map == null ? null : _place(map);
}

void onWidgetTap(void Function(Place place) open) => _phone.setMethodCallHandler((call) async {
      if (call.method == 'openCity') open(_place(call.arguments));
    });

double kilometres(num lat1, num lon1, num lat2, num lon2) {
  double rad(num degrees) => degrees * pi / 180;
  final a = pow(sin(rad(lat2 - lat1) / 2), 2) + cos(rad(lat1)) * cos(rad(lat2)) * pow(sin(rad(lon2 - lon1) / 2), 2);
  return 12742 * asin(sqrt(a));
}

/// The nearest city that has an AQI now, if there is one within 100 km.
City? nearestCity(List<City> cities, num lat, num lon) {
  City? best;
  var least = 100.0;
  for (final city in cities) {
    if (city.aqi == null || city.lat == null || city.lon == null) continue;
    final away = kilometres(lat, lon, city.lat!, city.lon!);
    if (away < least) (best, least) = (city, away);
  }
  return best;
}

enum Finding { found, denied, unknown, tooFar }

/// Finds the person's city and gives it to the widget. Asks for permission only when [ask] is true.
Future<(Finding, Place?)> findMyCity(List<City> cities, {required bool ask}) async {
  final List? spot;
  try {
    spot = await _ask<List>('location', {'ask': ask});
  } on PlatformException {
    return (Finding.denied, null);
  }
  if (spot == null) return (Finding.unknown, null);
  final city = nearestCity(cities, spot[0], spot[1]);
  if (city == null) return (Finding.tooFar, null);
  final place = (slug: city.slug, name: city.name, state: city.state);
  await saveCity(place, follow: true);
  return (Finding.found, place);
}
