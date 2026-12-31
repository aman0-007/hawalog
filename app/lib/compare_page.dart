library;

import 'package:material_ui/material_ui.dart';

import 'aqi.dart';
import 'chart.dart';
import 'data.dart';
import 'look.dart';
import 'parts.dart';
import 'search.dart';
import 'shell.dart';

const _least = 2, _most = 4;

class ComparePage extends StatefulWidget {
  const ComparePage({super.key});

  @override
  State<ComparePage> createState() => _ComparePageState();
}

class _ComparePageState extends State<ComparePage> {
  bool _adding = false;

  void _choose(List<String> slugs) {
    Shell.of(context).setCompared(slugs);
    setState(() => _adding = false);
  }

  @override
  Widget build(BuildContext context) {
    final chosen = Shell.of(context).compared;
    return DataBuilder(
      files: ['home.json', for (final slug in chosen) 'city/$slug.json'],
      builder: (context, source) {
        final home = source.files?.first;
        final list = [for (final city in home?['cities'] ?? const []) City(city)];
        final cities = source.files?.skip(1).toList();
        final latest = home?['latest'] as String?;
        final now = [for (final city in cities ?? const <Json>[]) City(city)];
        final known = now.where((city) => city.aqi != null).toList()..sort((a, b) => a.aqi!.compareTo(b.aqi!));
        return PageBody(
          latest: latest,
          saved: source.saved,
          children: [
            PageTitle('Compare cities',
                latest != null ? '24-hour AQI at ${moment(toIst(latest))}' : source.failed ? 'No update to show' : 'Loading readings…'),
            Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              for (final city in now)
                PillButton(
                  city.name,
                  icon: chosen.length > _least ? Icons.close : null,
                  iconLast: true,
                  onTap: chosen.length > _least ? () => _choose([...chosen]..remove(city.slug)) : null,
                ),
              if (list.isNotEmpty && chosen.length < _most && !_adding)
                PillButton('Add city', icon: Icons.add, onTap: () => setState(() => _adding = true)),
              if (list.isNotEmpty)
                Note('${chosen.length} of $_most cities.'
                    '${chosen.length == _most ? ' Remove one to add another.' : chosen.length == _least ? ' Keep at least 2.' : ''}'),
            ]),
            if (_adding)
              CitySearch(
                label: 'Add a city',
                autofocus: true,
                cities: list.where((city) => !chosen.contains(city.slug)).toList(),
                onPick: (city) => _choose([...chosen, city.slug]),
              ),
            if (source.failed)
              const Failed()
            else if (cities == null)
              const Loading()
            else ...[
              if (known.isNotEmpty) Weasels(cities: known),
              for (final city in now)
                if (city.aqi == null) Text('${city.name} has no AQI right now.'),
              Panel(title: 'Pollutants', note: 'AQI score', child: _Table(cities: cities)),
              Panel(
                title: 'Last 30 days',
                note: 'Average AQI of each day',
                night: true,
                child: Builder(builder: (context) {
                  final night = Look.of(context);
                  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    for (final city in cities) ...[
                      Text.rich(TextSpan(
                        text: '${city['city']}  ',
                        style: textStyle(night.text, size: 17, weight: bold),
                        children: [TextSpan(text: _mean(city), style: textStyle(night.soft, size: 14))],
                      )),
                      WeaselChart(points: dayReadings(city['days']), byDay: true, height: 210, title: '${city['city']}, daily average AQI'),
                      const SizedBox(height: 16),
                    ],
                    Note('Every chart uses the same 0 to 500 scale. A dash means a day without data. '
                        'Records began on ${fullDay(toIst(cities.first['first']))}.'),
                  ]);
                }),
              ),
            ],
          ],
        );
      },
    );
  }

  String _mean(Json city) {
    final mean = average([for (final row in city['days']) row[1] as num?]);
    return mean == null ? 'No data' : 'Average $mean ${levelName(mean)}';
  }
}

class _Table extends StatelessWidget {
  const _Table({required this.cities});
  final List<Json> cities;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    Widget cell(Widget child) => Padding(padding: const EdgeInsets.fromLTRB(2, 9, 1, 9), child: child);
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: box.maxWidth),
          child: Table(
            defaultColumnWidth: const IntrinsicColumnWidth(flex: 1),
            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
            border: TableBorder(horizontalInside: BorderSide(color: look.line)),
            children: [
              TableRow(children: [
                const SizedBox.shrink(),
                for (final city in cities) cell(Text(city['city'], style: textStyle(look.text, size: 15, weight: bold))),
              ]),
              for (final (row, pollutant) in (cities.first['pollutants'] as List).indexed)
                TableRow(children: [
                  cell(Text(pollutant[0], style: textStyle(look.text, weight: medium))),
                  for (final city in cities) cell(_Score(city['pollutants'][row][1])),
                ]),
            ],
          ),
        ),
      ),
    );
  }
}

class _Score extends StatelessWidget {
  const _Score(this.value);
  final num? value;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('${value ?? '–'}', style: textStyle(look.text, size: 18, weight: bold, height: 1.2)),
      Row(mainAxisSize: MainAxisSize.min, spacing: 4, children: [
        Dot(value, size: 8),
        Text(levelName(value), style: textStyle(look.text, size: 12.5)),
      ]),
    ]);
  }
}
