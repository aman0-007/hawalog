library;

import 'package:flutter/widgets.dart' hide Hero;

import 'aqi.dart';
import 'data.dart';
import 'india_map.dart';
import 'look.dart';
import 'parts.dart';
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
              Text('Longer means a higher air quality index (AQI), averaged over 24 hours. $when'),
              CitySearch(cities: cities, onPick: (city) => Shell.of(context).openCity(city.slug, city.name, city.state)),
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
