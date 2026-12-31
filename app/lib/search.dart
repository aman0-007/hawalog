library;

import 'package:material_ui/material_ui.dart';

import 'data.dart';
import 'look.dart';
import 'aqi.dart';

/// Names that start with the text come first, then names that contain it.
List<City> findCities(List<City> cities, String text) {
  final wanted = text.trim().toLowerCase();
  if (wanted.isEmpty) return [];
  final starts = <City>[], contains = <City>[];
  for (final city in cities) {
    final name = city.name.toLowerCase();
    if (name.startsWith(wanted)) {
      starts.add(city);
    } else if (name.contains(wanted) || city.state.toLowerCase().startsWith(wanted)) {
      contains.add(city);
    }
  }
  return [...starts, ...contains].take(7).toList();
}

class CitySearch extends StatefulWidget {
  const CitySearch({super.key, required this.cities, required this.onPick, this.label = 'Search a city', this.showAqi = true, this.autofocus = false});
  final List<City> cities;
  final void Function(City city) onPick;
  final String label;
  final bool showAqi, autofocus;

  @override
  State<CitySearch> createState() => _CitySearchState();
}

class _CitySearchState extends State<CitySearch> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _pick(City city) {
    FocusScope.of(context).unfocus();
    setState(_text.clear);
    widget.onPick(city);
  }

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final found = findCities(widget.cities, _text.text);
    return Material(
      color: look.card,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: Column(children: [
        TextField(
          controller: _text,
          autofocus: widget.autofocus,
          enabled: widget.cities.isNotEmpty,
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => found.isEmpty ? null : _pick(found.first),
          textInputAction: TextInputAction.search,
          style: textStyle(look.text, size: 17),
          cursorColor: look.text,
          decoration: InputDecoration(
            hintText: widget.label,
            hintStyle: textStyle(look.soft, size: 17),
            prefixIcon: Icon(Icons.search, color: look.soft),
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(vertical: 13),
          ),
        ),
        for (final city in found)
          InkWell(
            onTap: () => _pick(city),
            child: Container(
              constraints: const BoxConstraints(minHeight: 52),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
              decoration: BoxDecoration(border: Border(top: BorderSide(color: look.line))),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(city.name, style: textStyle(look.text)),
                    if (city.state.isNotEmpty) Text(city.state, style: textStyle(look.soft, size: 14)),
                  ]),
                ),
                if (widget.showAqi) Text('${city.aqi ?? ''} ${levelName(city.aqi)}', style: textStyle(look.text)),
              ]),
            ),
          ),
        if (found.isEmpty && _text.text.trim().isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 14),
            child: Text('No city found. CPCB has no station there.', style: textStyle(look.soft)),
          ),
      ]),
    );
  }
}
