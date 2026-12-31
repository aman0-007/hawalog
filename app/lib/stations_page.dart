library;

import 'package:material_ui/material_ui.dart';

import 'aqi.dart';
import 'data.dart';
import 'look.dart';
import 'parts.dart';
import 'search.dart';

const _step = 10;
const _labels = ['Reliable', 'Watch', 'Unreliable'];
const _received = Color(0xFF7D8CF0);
const _kinds = {'r': 'Received', 'm': 'Missing', 's': 'Stuck', 'j': 'Jump', 'f': 'Not read'};

/// Each square stands for 3 hours and shows the worst thing that happened in them.
List<String> weekBlocks(String hours) => [
      for (var i = 0; i + 3 <= hours.length; i += 3)
        ['m', 's', 'j', 'r', 'f', '-'].firstWhere(hours.substring(i, i + 3).contains, orElse: () => '-'),
    ];

class StationsPage extends StatefulWidget {
  const StationsPage({super.key});

  @override
  State<StationsPage> createState() => _StationsPageState();
}

class _StationsPageState extends State<StationsPage> {
  City? _city;
  int _shown = _step;
  String? _open;

  @override
  Widget build(BuildContext context) => DataBuilder(
        files: const ['stations.json'],
        builder: (context, source) {
          final file = source.files?.first;
          final all = [for (final station in file?['stations'] ?? const []) station as Json];
          final stations = _city == null ? all : all.where((station) => station['slug'] == _city!.slug).toList();
          final scored = stations.any((station) => station['score'] != null);
          final cities = {for (final station in all) station['slug']: City({'slug': station['slug'], 'city': station['city']})};
          int count(String label) => stations.where((station) => station['label'] == label).length;
          return PageBody(
            latest: file?['latest'],
            saved: source.saved,
            children: [
              const PageTitle('Station health', 'How complete and believable each station’s readings are, over 30 days'),
              if (_city == null)
                CitySearch(
                  label: 'Filter by city',
                  showAqi: false,
                  cities: cities.values.toList(),
                  onPick: (city) => setState(() {
                    _city = city;
                    _shown = _step;
                    _open = null;
                  }),
                )
              else
                Align(
                  alignment: Alignment.centerLeft,
                  child: PillButton(_city!.name, icon: Icons.close, iconLast: true, onTap: () => setState(() => _city = null)),
                ),
              if (source.failed)
                const Failed()
              else if (file == null)
                const Loading(rows: 6, height: 64)
              else ...[
                _Totals({
                  'Stations': '${stations.length}',
                  for (final label in _labels) label: scored ? '${count(label)}' : '–',
                }),
                Panel(
                  title: 'Reliability score',
                  note: scored ? 'Lowest first' : 'Most problems first',
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (!scored) const Note('Scores appear once a station has 8 readings, about one day.'),
                    const Note('Tap a station to see its last 7 days.'),
                    const SizedBox(height: 10),
                    for (final station in stations.take(_shown))
                      _Station(
                        station: station,
                        weekStart: file['weekStart'],
                        open: station['id'] == (_open ?? stations.first['id']),
                        onTap: () => setState(() => _open = station['id']),
                      ),
                    if (_shown < stations.length)
                      Padding(
                        padding: const EdgeInsets.only(top: 14),
                        child: PillButton('Show more (${stations.length - _shown} left)',
                            color: Look.of(context).muted, onTap: () => setState(() => _shown += _step * 2)),
                      ),
                  ]),
                ),
                const _Rules(),
              ],
            ],
          );
        },
      );
}

class _Totals extends StatelessWidget {
  const _Totals(this.values);
  final Map<String, String> values;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    Widget box(MapEntry<String, String> item) => Expanded(
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(color: look.card, borderRadius: BorderRadius.circular(28)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(item.key, style: textStyle(look.soft)),
              Text(item.value, style: textStyle(look.text, size: 34, weight: bold, height: 1.15)),
            ]),
          ),
        );
    final items = values.entries.toList();
    return Column(spacing: 16, children: [
      Row(spacing: 16, children: [box(items[0]), box(items[1])]),
      Row(spacing: 16, children: [box(items[2]), box(items[3])]),
    ]);
  }
}

class _Station extends StatelessWidget {
  const _Station({required this.station, required this.weekStart, required this.open, required this.onTap});
  final Json station;
  final String weekStart;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final score = station['score'] as num?;
    final expected = station['expected'] as num;
    final jumps = station['jump'] as num;
    return Material(
      color: open ? look.muted : look.card,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(station['name'], style: textStyle(look.text, weight: medium)),
                  Note('${station['missing']} missing, ${station['stuck']} stuck${jumps > 0 ? ', $jumps jumped' : ''} '
                      'of $expected ${expected == 1 ? 'reading' : 'readings'}'),
                  if (station['far'] == true) const Note('Far from nearby stations today'),
                ]),
              ),
              const SizedBox(width: 12),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text('${score ?? '–'}', style: textStyle(look.text, size: 20, weight: bold, height: 1.1)),
                Note(station['label']),
              ]),
            ]),
            if (score != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                    value: score / 100, minHeight: 8, color: look.text, backgroundColor: open ? look.line : look.muted),
              ),
            if (open) _Week(hours: station['week'], start: toIst(weekStart)),
          ]),
        ),
      ),
    );
  }
}

class _Week extends StatelessWidget {
  const _Week({required this.hours, required this.start});
  final String hours;
  final DateTime start;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final blocks = weekBlocks(hours);
    int count(String letter) => blocks.where((block) => block == letter).length;
    final small = textStyle(look.soft, size: 12, height: 1.2);
    return Semantics(
      label: 'Last 7 days: ${_kinds.entries.map((kind) => '${kind.value} ${count(kind.key)}').join(', ')}',
      excludeSemantics: true,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 4, children: [
        const Note('Last 7 days, 3 hours a square'),
        Row(children: [
          const SizedBox(width: 48),
          for (final time in ['12 am', '6 am', '12 pm', '6 pm']) Expanded(child: Text(time, style: small)),
        ]),
        for (var day = 0; day < 7; day++)
          Row(children: [
            SizedBox(width: 48, child: Text(dayText(start.add(Duration(days: day))), style: small)),
            for (var block = 0; block < 8; block++)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(right: 3),
                  child: _Square(day * 8 + block < blocks.length ? blocks[day * 8 + block] : '-', height: 20),
                ),
              ),
          ]),
        const SizedBox(height: 4),
        Wrap(spacing: 14, runSpacing: 6, children: [
          for (final MapEntry(key: letter, value: name) in _kinds.entries)
            if ('rms'.contains(letter) || count(letter) > 0)
              Row(mainAxisSize: MainAxisSize.min, spacing: 7, children: [
                SizedBox(width: 14, child: _Square(letter, height: 14)),
                Text('$name ${count(letter)}', style: textStyle(look.text, size: 14)),
              ]),
        ]),
      ]),
    );
  }
}

/// Shape as well as colour tells the kinds apart.
class _Square extends StatelessWidget {
  const _Square(this.letter, {required this.height});
  final String letter;
  final double height;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final round = BorderRadius.circular(5);
    return switch (letter) {
      'r' => Container(height: height, decoration: BoxDecoration(color: _received, borderRadius: round)),
      'm' => Container(height: height, decoration: BoxDecoration(border: Border.all(color: look.soft), borderRadius: round)),
      's' => Container(
          height: height,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: look.text, borderRadius: round),
          child: Container(width: 6, height: 6, decoration: BoxDecoration(color: look.card, shape: BoxShape.circle)),
        ),
      'j' => Container(
          height: height,
          decoration: BoxDecoration(
            borderRadius: round,
            gradient: LinearGradient(
              begin: Alignment.topLeft, end: Alignment.bottomRight,
              colors: [_received, _received, look.text, look.text], stops: const [0, .5, .5, 1],
            ),
          ),
        ),
      'f' => SizedBox(
          height: height,
          child: FractionallySizedBox(widthFactor: .6, child: Center(child: Container(height: 2, color: look.soft))),
        ),
      _ => SizedBox(height: height),
    };
  }
}

class _Rules extends StatelessWidget {
  const _Rules();

  @override
  Widget build(BuildContext context) => Panel(
        title: 'How the score works',
        note: 'Our own rule',
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 10, children: [
          Text('Score = good readings ÷ expected readings × 100', style: textStyle(Look.of(context).text, weight: medium)),
          for (final rule in const [
            'We read the CPCB feed about every 3 hours. Missing: the feed came, but this station had no value.',
            'Stuck: nothing changed for 6 hours or more, or the dust reading (PM) was flat for a whole day.',
            'Jump: a value moved further than a long average can in that time.',
            'Times when we could not read the feed are not counted.',
            'Reliable 90 or more. Watch 75 to 89. Unreliable below 75.',
            '“Far from nearby stations” is only a hint. It does not lower the score, because some places really are dirtier.',
          ])
            Text(rule),
        ]),
      );
}
