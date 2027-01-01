library;

import 'package:material_ui/material_ui.dart';

import 'aqi.dart';
import 'chart.dart';
import 'data.dart';
import 'look.dart';
import 'parts.dart';
import 'phone.dart';
import 'shell.dart';
import 'weasel.dart';

class CityPage extends StatelessWidget {
  const CityPage({super.key, required this.slug, required this.name, required this.state});
  final String slug, name, state;

  @override
  Widget build(BuildContext context) => DataBuilder(
        files: ['city/$slug.json'],
        builder: (context, source) {
          final now = source.files?.first;
          final latest = now?['latest'] as String?;
          final hours = readings(now?['hours'] ?? const []);
          final days = dayReadings(now?['days'] ?? const []);
          final hoursKnown = hours.where((point) => point.aqi != null).length;
          final daysKnown = days.where((point) => point.aqi != null).length;
          final mean = average(days.map((point) => point.aqi));
          final when = latest != null
              ? '24-hour AQI at ${moment(toIst(latest))}'
              : source.failed ? 'No update to show' : 'Loading readings…';
          return PageBody(
            latest: latest,
            saved: source.saved,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: PillButton('Back', icon: Icons.arrow_back, onTap: () => Shell.of(context).closeCity()),
              ),
              PageTitle(name, '${state.isEmpty || state == name ? '' : '$state. '}$when'),
              PillButton('Compare this city', icon: Icons.view_column_outlined, onTap: () => Shell.of(context).compareWith(slug)),
              _WidgetButton(place: (slug: slug, name: name, state: state)),
              if (source.failed)
                const Failed()
              else if (now == null)
                const Loading(rows: 4, height: 80)
              else ...[
                if (now['aqi'] == null) const _NoAqi() else _Now(now: now, mean: mean, daysKnown: daysKnown),
                Panel(
                  title: 'Last 24 hours',
                  note: 'Taller means worse air',
                  night: true,
                  child: hoursKnown == 0
                      ? const Empty('No AQI in the last 24 hours', text: 'Too few pollutants had enough data.')
                      : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          WeaselChart(points: hours, byDay: false, title: '$name, AQI in the last 24 hours'),
                          if (hoursKnown < 24) const SizedBox(height: 10),
                          if (hoursKnown < 24)
                            const Note('Each weasel is one reading. CPCB is read every 3 hours. OpenAQ fills the hours in '
                                'between about half a day later, for the stations it covers.'),
                        ]),
                ),
                Panel(title: 'Pollutants', note: 'AQI score of each', child: _Pollutants(rows: now['pollutants'])),
                Panel(
                  title: 'Last 30 days',
                  note: 'Average AQI of each day',
                  night: true,
                  child: daysKnown == 0
                      ? const Empty('No AQI in the last 30 days')
                      : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          WeaselChart(points: days, byDay: true, title: '$name, daily average AQI'),
                          if (daysKnown < 30) const SizedBox(height: 10),
                          if (daysKnown < 30)
                            Note('A dash means a day without data. Records began on ${fullDay(toIst(now['first']))}.'),
                        ]),
                ),
              ],
            ],
          );
        },
      );
}

class _Now extends StatelessWidget {
  const _Now({required this.now, required this.mean, required this.daysKnown});
  final Json now;
  final int? mean;
  final int daysKnown;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    Widget fact(String name, String value) => Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(border: Border(top: BorderSide(color: look.text))),
          child: Row(children: [
            Expanded(child: Text(name)),
            Text(value, style: textStyle(look.text, weight: medium)),
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      LongWeasel(aqi: now['aqi']),
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: MediaQuery.withNoTextScaling(child: Aqi(now['aqi'], big: true)),
      ),
      const SizedBox(height: 16),
      fact('Main pollutant', '${now['main']}'),
      fact('Stations used', '${now['used']} of ${now['total']}'),
      fact(daysKnown == 1 ? 'Average today' : 'Average of $daysKnown days', '${mean ?? ''} ${levelName(mean)}'),
    ]);
  }
}

class _NoAqi extends StatelessWidget {
  const _NoAqi();

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
        Text('No AQI right now', style: textStyle(Look.of(context).text, size: 24, weight: bold)),
        const Text('CPCB needs at least 3 pollutants from a station, one of them PM2.5 or PM10. '
            'No station here has that at the moment.'),
        PillButton('Check station health', solid: true, onTap: () => Shell.of(context).openTab(2)),
      ]);
}

class _Pollutants extends StatelessWidget {
  const _Pollutants({required this.rows});
  final List rows;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final [name as String, score as num?, low as num?, high as num?, ...] in rows)
        Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(border: Border(top: BorderSide(color: look.line))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 6, children: [
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(name, style: textStyle(look.text, weight: medium)),
                  Note('${name == 'CO' || name == 'O3' ? 8 : 24}-hour average'),
                ]),
              ),
              Aqi(score),
            ]),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: (score ?? 0) / 500,
                minHeight: 12,
                color: look.text,
                backgroundColor: look.muted,
                semanticsLabel: name,
              ),
            ),
            if (low != null && high != null) Note('Stations: $low to $high'),
          ]),
        ),
      const SizedBox(height: 6),
      const Note('All numbers are AQI scores, averaged over the city’s stations. The range covers every station’s '
          'last 24 hours. At each station, the highest score sets the AQI.'),
    ]);
  }
}

/// Puts this city in the home-screen widget.
class _WidgetButton extends StatefulWidget {
  const _WidgetButton({required this.place});
  final Place place;

  @override
  State<_WidgetButton> createState() => _WidgetButtonState();
}

class _WidgetButtonState extends State<_WidgetButton> {
  bool _mine = false, _follow = false, _always = false;
  WidgetStyle _style = WidgetStyle.clear;
  String? _message;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    final mine = await savedCity();
    final style = await widgetStyle();
    final always = await followsAlways();
    if (!mounted) return;
    setState(() {
      _style = style;
      _always = always;
      _mine = mine?.place.slug == widget.place.slug;
      _follow = mine?.follow ?? false;
    });
  }

  Future<void> _use() async {
    if (!_mine) await saveCity(widget.place, follow: false);
    final answer = await addWidget();
    await _check();
    if (!mounted) return;
    setState(() => _message = switch (answer) {
          'there' => 'Your widget shows ${widget.place.name}.',
          'by hand' => 'Now hold an empty spot on your home screen, tap Widgets and choose Wheezel.',
          _ => null, // Android shows its own question
        });
  }

  Future<void> _followAlways() async {
    final allowed = await allowAlways();
    if (!mounted) return;
    setState(() {
      _always = allowed;
      _message = allowed
          ? null
          : 'Not turned on. You can allow it in Android’s settings: Apps, Wheezel, Permissions, Location, Allow all the time.';
    });
  }

  Future<void> _paint(WidgetStyle style) async {
    setState(() => _style = style);
    await setWidgetStyle(style);
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
        PillButton(_mine ? 'Your widget city' : 'Show in widget',
            icon: _mine ? Icons.check : Icons.widgets_outlined, onTap: _use),
        if (_mine && _follow && _always) const Text('The widget changes its city by itself when you travel.'),
        if (_mine && _follow && !_always) ...[
          const Text('Chosen by your location when you open the app. To change it even when the app is closed, '
              'choose “Allow all the time” on the next screen. Your location stays on your phone.'),
          PillButton('Change city automatically', icon: Icons.explore_outlined, onTap: _followAlways),
        ],
        if (_message != null) Text(_message!),
        if (_mine) const Text('Widget background'),
        if (_mine)
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final (style, name) in const [
              (WidgetStyle.clear, 'Clear'),
              (WidgetStyle.tinted, 'Tinted'),
              (WidgetStyle.solid, 'Solid'),
            ])
              Semantics(
                selected: style == _style,
                child: PillButton(name, solid: style == _style, onTap: () => _paint(style)),
              ),
          ]),
      ]);
}
