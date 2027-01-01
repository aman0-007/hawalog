library;

import 'package:material_ui/material_ui.dart' hide Hero;

import 'aqi.dart';
import 'data.dart';
import 'india_map.dart';
import 'look.dart';
import 'parts.dart';
import 'phone.dart';
import 'search.dart';
import 'shell.dart';
import 'weasel.dart';

const _big = {'delhi', 'mumbai', 'kolkata', 'bengaluru', 'chennai', 'hyderabad', 'pune', 'ahmedabad', 'jaipur', 'lucknow'};

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) => DataBuilder(
        files: const ['home.json'],
        builder: (context, source) {
          final home = source.files?.first;
          final cities = [for (final city in home?['cities'] ?? const []) City(city)];
          final ranked = cities.where((city) => city.aqi != null).toList()..sort((a, b) => b.aqi!.compareTo(a.aqi!));
          final big = ranked.where((city) => _big.contains(city.slug)).toList().reversed.toList();
          final latest = home?['latest'] as String?;
          final when = latest != null
              ? 'Readings from ${moment(toIst(latest))}.'
              : source.failed ? 'No update to show.' : 'Loading readings…';
          return PageBody(
            latest: latest,
            saved: source.saved,
            top: const Hero(),
            children: [
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const UpdateNotice(),
                Text('Longer means a higher air quality index (AQI), averaged over 24 hours. $when'),
              ]),
              CitySearch(cities: cities, onPick: (city) => Shell.of(context).openCity(city.slug, city.name, city.state)),
              if (cities.isNotEmpty) _MyLocation(cities: cities),
              if (source.failed)
                const Failed()
              else if (home == null)
                const Loading(rows: 8)
              else if (ranked.isEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  decoration: BoxDecoration(color: Look.of(context).card, borderRadius: BorderRadius.circular(28)),
                  child: Empty('No readings to show',
                      text: 'CPCB sent no usable data for this hour, and OpenAQ had none to fill the gap.',
                      action: PillButton('Check station health', solid: true, onTap: () => Shell.of(context).openTab(2))),
                )
              else ...[
                if (big.isNotEmpty) Weasels(cities: big),
                Panel(
                  title: 'City map',
                  note: '${ranked.length} cities have an AQI',
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    IndiaMap(cities: cities),
                    const SizedBox(height: 14),
                    const AqiScale(),
                  ]),
                ),
                Panel(title: 'Worst cities', note: 'Highest AQI first', child: CityRows(cities: ranked.take(5).toList())),
                Panel(
                  title: 'Best cities',
                  note: 'Lowest AQI first',
                  child: CityRows(cities: ranked.reversed.take(5).toList()),
                ),
              ],
            ],
          );
        },
      );
}

class _MyLocation extends StatefulWidget {
  const _MyLocation({required this.cities});
  final List<City> cities;

  @override
  State<_MyLocation> createState() => _MyLocationState();
}

class _MyLocationState extends State<_MyLocation> {
  bool _busy = false;
  String? _problem;

  Future<void> _find() async {
    setState(() {
      _busy = true;
      _problem = null;
    });
    final (finding, place) = await findMyCity(widget.cities, ask: true);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _problem = switch (finding) {
        Finding.found => null,
        Finding.denied => 'Location is not allowed. You can search your city instead.',
        Finding.unknown => 'Your location was not found. Turn on location, or search your city.',
        Finding.tooFar => 'No city within 100 km of you has a reading now.',
      };
    });
    if (place != null) Shell.of(context).openCity(place.slug, place.name, place.state);
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 8, children: [
        PillButton(_busy ? 'Finding your city…' : 'Use my location', icon: Icons.my_location, onTap: _busy ? null : _find),
        if (_problem != null) Text(_problem!),
      ]);
}
