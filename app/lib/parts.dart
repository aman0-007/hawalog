/// Small pieces that several pages share.
library;

import 'package:material_ui/material_ui.dart' hide Hero;
import 'package:url_launcher/url_launcher.dart';

import 'aqi.dart';
import 'data.dart';
import 'look.dart';
import 'shell.dart';
import 'weasel.dart';

/// A scrolling page: logo row, then the content, then the credits. Pull down to refresh.
class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.children, this.top, this.latest, this.saved = false});
  final List<Widget> children;
  final Widget? top; // full width, for the headline weasel
  final String? latest;
  final bool saved;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final side = ((MediaQuery.sizeOf(context).width - 640) / 2).clamp(16.0, double.infinity);
    Widget inset(Widget child) => Padding(padding: EdgeInsets.symmetric(horizontal: side), child: child);
    return RefreshIndicator(
      color: look.onAction,
      backgroundColor: look.action,
      onRefresh: () async {
        refresh();
        await Future<void>.delayed(const Duration(milliseconds: 600));
      },
      child: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 6, 4),
            child: Row(children: [
              const Logo(),
              const Spacer(),
              IconButton(
                onPressed: Shell.of(context).switchTheme,
                tooltip: 'Switch between light and dark',
                color: look.text,
                icon: Icon(look.dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
              ),
            ]),
          ),
          if (latest != null) inset(StaleNotice(latest: latest!, saved: saved)),
          ?top,
          const SizedBox(height: 16),
          for (final child in children) ...[inset(child), const SizedBox(height: 16)],
          inset(const Credits()),
        ],
      ),
    );
  }
}

class Credits extends StatelessWidget {
  const Credits({super.key});

  @override
  Widget build(BuildContext context) {
    final soft = textStyle(Look.of(context).soft, size: 14);
    InlineSpan link(String text, String address) => WidgetSpan(
          alignment: PlaceholderAlignment.baseline,
          baseline: TextBaseline.alphabetic,
          child: Semantics(
            link: true,
            child: GestureDetector(
              onTap: () => launchUrl(Uri.parse(address), mode: LaunchMode.externalApplication),
              child: Text(text,
                  textScaler: TextScaler.noScaling,
                  style: soft.copyWith(decoration: TextDecoration.underline, decorationColor: soft.color)),
            ),
          ),
        );
    return Text.rich(
      style: soft,
      TextSpan(children: [
        const TextSpan(text: 'Data: '),
        link('CPCB via data.gov.in', 'https://www.data.gov.in/resource/real-time-air-quality-index-various-locations'),
        const TextSpan(text: ', the hours in between from '),
        link('OpenAQ', 'https://openaq.org'),
        const TextSpan(text: '. AQI: '),
        link('CPCB method', 'https://smartnet.niua.org/sites/default/files/resources/Air%20Quality%20Index.pdf'),
        const TextSpan(text: '. City AQI is the average of its stations. Map: '),
        link('DataMeet', 'https://github.com/datameet/maps'),
        const TextSpan(text: ', CC BY 4.0, simplified. Code: '),
        link('GitHub', 'https://github.com/aman0-007/wheezel'),
        const TextSpan(text: '. Version $appVersion.'),
      ]),
    );
  }
}

class Panel extends StatelessWidget {
  const Panel({super.key, required this.title, this.note, this.night = false, required this.child});
  final String title;
  final String? note;
  final bool night;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final look = night ? Look.of(context).night : Look.of(context);
    return Look(
      palette: look,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: look.card, borderRadius: BorderRadius.circular(28)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            children: [
              Semantics(header: true, child: Text(title, style: textStyle(look.text, size: 22, weight: bold, height: 1.3))),
              if (note != null) Note(note!),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ]),
      ),
    );
  }
}

class Note extends StatelessWidget {
  const Note(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Text(text, style: textStyle(Look.of(context).soft, size: 14));
}

class Dot extends StatelessWidget {
  const Dot(this.aqi, {super.key, this.size = 12});
  final num? aqi;
  final double size;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: look.level(levelOf(aqi)),
        shape: BoxShape.circle,
        border: Border.all(color: look.text, width: 1.5, strokeAlign: BorderSide.strokeAlignOutside),
      ),
    );
  }
}

/// An AQI is never shown by colour alone: the number and the level name come with it.
class Aqi extends StatelessWidget {
  const Aqi(this.value, {super.key, this.big = false});
  final num? value;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Semantics(
      label: value == null ? 'No data' : 'AQI $value, ${levelName(value)}',
      excludeSemantics: true,
      // Already large, so big system text enlarges it only a little and the city name keeps its space.
      child: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.1, child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text('${value ?? '–'}', style: textStyle(look.text, size: big ? 112 : 24, weight: bold, height: big ? .95 : 1.2)),
          SizedBox(width: big ? 18 : 10),
          // Centred on the name, and the name sits on the same line as the number.
          Row(mainAxisSize: MainAxisSize.min, spacing: big ? 10 : 7, children: [
            Dot(value, size: big ? 18 : 11),
            Text(levelName(value), style: textStyle(look.text, size: big ? 26 : 16, weight: big ? medium : FontWeight.w400)),
          ]),
        ],
      )),
    );
  }
}

class AqiScale extends StatelessWidget {
  const AqiScale({super.key});

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    Widget item(num? value, String text) => Row(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(width: 2),
          Dot(value, size: 11),
          const SizedBox(width: 9),
          Flexible(child: Text(text, style: textStyle(look.text, size: 14))),
        ]);
    return Wrap(spacing: 18, runSpacing: 8, children: [
      for (final level in levels) item(level.to, '${level.name} ${level.from}–${level.to}'),
      item(null, 'No data'),
    ]);
  }
}

/// Weasels as bars: the longer the weasel, the worse the air.
class Weasels extends StatelessWidget {
  const Weasels({super.key, required this.cities});
  final List<City> cities; // each with an AQI

  @override
  Widget build(BuildContext context) {
    final highest = cities.fold<num>(0, (top, city) => city.aqi! > top ? city.aqi! : top);
    final end = [300, 400].firstWhere((mark) => highest <= mark, orElse: () => 500);
    return Column(children: [
      for (final city in cities)
        InkWell(
          onTap: () => Shell.of(context).openCity(city.slug, city.name, city.state),
          child: Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 10),
            child: Column(children: [
              Row(children: [
                Expanded(child: Text(city.name, style: textStyle(Look.of(context).text, size: 19, weight: medium))),
                Aqi(city.aqi),
              ]),
              WeaselBar(aqi: city.aqi!, share: city.aqi! / end),
            ]),
          ),
        ),
    ]);
  }
}

class CityRows extends StatelessWidget {
  const CityRows({super.key, required this.cities});
  final List<City> cities;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Column(children: [
      for (final (index, city) in cities.indexed)
        InkWell(
          onTap: () => Shell.of(context).openCity(city.slug, city.name, city.state),
          child: Container(
            constraints: const BoxConstraints(minHeight: 64),
            decoration: BoxDecoration(border: Border(top: BorderSide(color: look.line))),
            child: Row(children: [
              SizedBox(width: 32, child: Text('${index + 1}', style: textStyle(look.soft, weight: medium))),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(city.name, style: textStyle(look.text, weight: medium)),
                  Note(city.state),
                ]),
              ),
              Aqi(city.aqi),
            ]),
          ),
        ),
    ]);
  }
}

class StaleNotice extends StatelessWidget {
  const StaleNotice({super.key, required this.latest, required this.saved});
  final String latest;
  final bool saved;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final hours = DateTime.now().toUtc().difference(DateTime.parse(latest)).inHours;
    if (!saved && hours < staleAfterHours) return const SizedBox.shrink();
    final old = hours < 48 ? '$hours ${hours == 1 ? 'hour' : 'hours'}' : '${hours ~/ 24} days';
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: look.card, borderRadius: BorderRadius.circular(20)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(saved ? Icons.cloud_off_outlined : Icons.schedule, color: look.text),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(saved ? 'No connection. This is your last saved copy' : 'These readings are $old old',
                style: textStyle(look.text, weight: bold)),
            Text('Last update: ${moment(toIst(latest))}.${saved ? '' : ' Newer data has not arrived yet.'}',
                style: textStyle(look.soft)),
          ]),
        ),
      ]),
    );
  }
}

/// The website always knows the newest app. The APK does not come from a store, so the app itself must say so.
class UpdateNotice extends StatelessWidget {
  const UpdateNotice({super.key, this.current = appVersion});
  final String current;

  @override
  Widget build(BuildContext context) => DataBuilder(
        files: const ['app.json'],
        builder: (context, source) {
          final newest = source.files?.first['version'] as String?;
          if (newest == null || !isNewer(newest, than: current)) return const SizedBox.shrink();
          final look = Look.of(context);
          return Container(
            padding: const EdgeInsets.all(16),
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(color: look.card, borderRadius: BorderRadius.circular(20)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Version $newest is ready', style: textStyle(look.text, weight: bold)),
              Text('You have $current.', style: textStyle(look.soft)),
              const SizedBox(height: 12),
              PillButton('Download',
                  solid: true,
                  icon: Icons.download,
                  onTap: () => launchUrl(Uri.parse(newestApp), mode: LaunchMode.externalApplication)),
            ]),
          );
        },
      );
}

class Loading extends StatelessWidget {
  const Loading({super.key, this.rows = 5, this.height = 44});
  final int rows;
  final double height;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Semantics(
      label: 'Loading',
      child: Column(children: [
        for (var i = 0; i < rows; i++)
          Container(
            height: height,
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(color: look.card.withAlpha(110), borderRadius: BorderRadius.circular(28)),
          ),
      ]),
    );
  }
}

class Empty extends StatelessWidget {
  const Empty(this.title, {super.key, this.text, this.action});
  final String title;
  final String? text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(title, textAlign: TextAlign.center, style: textStyle(look.text, weight: bold)),
        if (text != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(text!, textAlign: TextAlign.center, style: textStyle(look.soft)),
          ),
        if (action != null) Padding(padding: const EdgeInsets.only(top: 14), child: Center(child: action)),
      ]),
    );
  }
}

class Failed extends StatelessWidget {
  const Failed({super.key});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(color: Look.of(context).card, borderRadius: BorderRadius.circular(28)),
        child: const Empty('The data did not load',
            text: 'Check your connection, then try again.',
            action: PillButton('Try again', onTap: refresh, solid: true)),
      );
}

class PillButton extends StatelessWidget {
  const PillButton(this.text, {super.key, required this.onTap, this.icon, this.iconLast = false, this.solid = false, this.color});
  final String text;
  final VoidCallback? onTap;
  final IconData? icon;
  final bool iconLast, solid;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final front = solid ? look.onAction : look.text;
    final parts = [
      if (icon != null) Icon(icon, size: 20, color: front),
      Flexible(child: Text(text, style: textStyle(front, weight: medium))),
    ];
    return Material(
      color: solid ? look.action : color ?? look.card,
      borderRadius: BorderRadius.circular(99),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(99),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 8,
            children: iconLast ? parts.reversed.toList() : parts,
          ),
        ),
      ),
    );
  }
}

class PageTitle extends StatelessWidget {
  const PageTitle(this.title, this.text, {super.key});
  final String title, text;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Semantics(header: true, child: Text(title, style: textStyle(look.text, size: 40, weight: bold, height: 1.05))),
      const SizedBox(height: 6),
      Text(text),
    ]);
  }
}
