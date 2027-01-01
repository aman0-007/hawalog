/// The app has no server of its own. It reads the same JSON files as the website.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';

/// Shown at the bottom of every page. The Android app workflow fills it in, with a new number for every build.
const appVersion = String.fromEnvironment('VERSION', defaultValue: 'dev');

/// True when [other] is a later version, such as 1.10.0 after 1.9.3. Never true for a build made on your own computer.
bool isNewer(String other, {String than = appVersion}) {
  final a = other.split('.').map(int.tryParse).toList(), b = than.split('.').map(int.tryParse).toList();
  if (a.length != 3 || b.length != 3 || a.contains(null) || b.contains(null)) return false;
  for (var i = 0; i < 3; i++) {
    if (a[i] != b[i]) return a[i]! > b[i]!;
  }
  return false;
}

const newestApp = 'https://github.com/aman0-007/wheezel/releases/latest/download/Wheezel.apk';
const dataAddress = 'https://aman0-007.github.io/wheezel/data';

typedef Json = Map<String, dynamic>;

class Loaded {
  const Loaded(this.json, {this.saved = false});
  final Json json;

  /// True when there was no connection and this is the copy from the last visit.
  final bool saved;
}

class City {
  City(Json json)
      : slug = json['slug'],
        name = json['city'],
        state = json['state'] ?? '',
        aqi = json['aqi'],
        lat = json['lat'],
        lon = json['lon'];
  final String slug, name, state;
  final num? aqi, lat, lon;
}

/// Downloads one file. Tests replace this with made-up data.
Future<String> Function(String file) download = (file) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
  try {
    final request = await client.getUrl(Uri.parse('$dataAddress/$file'));
    final reply = await request.close().timeout(const Duration(seconds: 20));
    if (reply.statusCode != 200) throw HttpException('HTTP ${reply.statusCode}');
    return await reply.transform(utf8.decoder).join().timeout(const Duration(seconds: 20));
  } finally {
    client.close(force: true);
  }
};

final _loaded = <String, Future<Loaded>>{};

/// Goes up by one on every refresh, so open pages load their files again.
final refreshes = ValueNotifier(0);
DateTime lastRefresh = DateTime.now();

void refresh() {
  _loaded.clear();
  lastRefresh = DateTime.now();
  refreshes.value++;
}

Future<void> clearSavedCopies() async {
  await for (final file in Directory.systemTemp.list()) {
    if (file is File && file.uri.pathSegments.last.startsWith('wheezel-')) await file.delete();
  }
}

Future<Loaded> load(String file) => _loaded[file] ??= _load(file);

Future<Loaded> _load(String file) async {
  final copy = File('${Directory.systemTemp.path}/wheezel-${file.replaceAll('/', '-')}');
  try {
    final text = await download(file);
    final json = jsonDecode(text) as Json;
    try {
      await copy.writeAsString(text);
    } on IOException {
      // The phone is full. The app still works, only without a saved copy.
    }
    return Loaded(json);
  } catch (_) {
    _loaded.remove(file); // let a retry ask again
    try {
      return Loaded(jsonDecode(await copy.readAsString()) as Json, saved: true);
    } catch (_) {
      throw const HttpException('No connection and no saved copy');
    }
  }
}

class Source {
  const Source({this.files, this.failed = false, this.saved = false});

  /// Null while loading or after a failure.
  final List<Json>? files;
  final bool failed, saved;
}

/// Loads files and rebuilds its page when they arrive.
class DataBuilder extends StatefulWidget {
  const DataBuilder({super.key, required this.files, required this.builder});
  final List<String> files;
  final Widget Function(BuildContext context, Source source) builder;

  @override
  State<DataBuilder> createState() => _DataBuilderState();
}

class _DataBuilderState extends State<DataBuilder> {
  Source _source = const Source();
  int _request = 0;

  @override
  void initState() {
    super.initState();
    refreshes.addListener(_start);
    _start();
  }

  @override
  void didUpdateWidget(DataBuilder old) {
    super.didUpdateWidget(old);
    if (old.files.join() != widget.files.join()) {
      _source = const Source();
      _start();
    }
  }

  @override
  void dispose() {
    refreshes.removeListener(_start);
    super.dispose();
  }

  Future<void> _start() async {
    final request = ++_request;
    Source result;
    try {
      final all = await Future.wait(widget.files.map(load));
      result = Source(files: [for (final one in all) one.json], saved: all.any((one) => one.saved));
    } catch (_) {
      result = const Source(failed: true);
    }
    // An older answer must not replace a newer one.
    if (mounted && request == _request) setState(() => _source = result);
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _source);
}
