/// The frame around every page: bottom tabs, the back button and light or dark.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'city_page.dart';
import 'compare_page.dart';
import 'data.dart';
import 'home_page.dart';
import 'look.dart';
import 'phone.dart';
import 'stations_page.dart';

class Shell extends StatefulWidget {
  const Shell({super.key});

  static ShellState of(BuildContext context) => context.findAncestorStateOfType<ShellState>()!;

  @override
  State<Shell> createState() => ShellState();
}

class ShellState extends State<Shell> with WidgetsBindingObserver {
  int _tab = 0;
  ({String slug, String name, String state})? _city;
  List<String> compared = ['delhi', 'mumbai', 'bengaluru'];
  bool? _dark; // null until the person chooses: follow the phone

  void openCity(String slug, String name, String state) => setState(() {
        _tab = 0;
        _city = (slug: slug, name: name, state: state);
      });
  void closeCity() => setState(() => _city = null);
  void openTab(int tab) => setState(() {
        _tab = tab;
        _city = null;
      });
  void setCompared(List<String> slugs) => setState(() => compared = slugs);

  /// The city comes first, next to the big cities that were compared before.
  void compareWith(String slug) {
    compared = [slug, ...compared.where((other) => other != slug)].take(3).toList();
    openTab(1);
  }

  bool get _isDark => _dark ?? MediaQuery.platformBrightnessOf(context) == Brightness.dark;

  Future<void> switchTheme() async {
    setState(() => _dark = !_isDark);
    await (await SharedPreferences.getInstance()).setBool('dark', _dark!);
    await refreshWidget(); // it uses the same colours
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SharedPreferences.getInstance().then((saved) {
      if (mounted) setState(() => _dark ??= saved.getBool('dark'));
    });
    void open(Place place) => openCity(place.slug, place.name, place.state);
    onWidgetTap(open);
    openedCity().then((place) => place == null || !mounted ? null : open(place));
    _updateWidget();
  }

  /// Every visit gives the widget the newest reading, and the nearest city if it follows the phone.
  Future<void> _updateWidget() async {
    final mine = await savedCity();
    if (mine == null) return;
    if (mine.follow) {
      try {
        final home = await load('home.json');
        await findMyCity([for (final city in home.json['cities']) City(city)], ask: false);
      } on Exception {
        // No connection: keep the city from last time.
      }
    }
    await refreshWidget();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Coming back to the app after half an hour loads the newest readings.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && DateTime.now().difference(lastRefresh).inMinutes >= 30) {
      refresh();
      _updateWidget();
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = _isDark ? darkPalette : lightPalette;
    final city = _city;
    final page = switch (_tab) {
      0 when city != null => CityPage(key: ValueKey(city.slug), slug: city.slug, name: city.name, state: city.state),
      0 => const HomePage(key: PageStorageKey('home')),
      // The key makes the page rebuild when other cities are chosen.
      1 => ComparePage(key: ValueKey(compared.join())),
      _ => const StationsPage(key: ValueKey('stations')),
    };
    return AnnotatedRegion(
      value: SystemUiOverlayStyle(
        statusBarColor: const Color(0x00000000),
        statusBarIconBrightness: _isDark ? Brightness.light : Brightness.dark,
        systemNavigationBarColor: palette.card,
        systemNavigationBarIconBrightness: _isDark ? Brightness.light : Brightness.dark,
      ),
      child: Look(
        palette: palette,
        child: PopScope(
          canPop: _tab == 0 && city == null,
          onPopInvokedWithResult: (didPop, _) => didPop ? null : openTab(0),
          child: Material(
            color: palette.page,
            textStyle: textStyle(palette.text),
            child: Column(children: [
              Expanded(child: SafeArea(bottom: false, child: page)),
              _Tabs(current: _tab, onTap: openTab),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Tabs extends StatelessWidget {
  const _Tabs({required this.current, required this.onTap});
  final int current;
  final void Function(int tab) onTap;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    const tabs = [
      (Icons.home_outlined, 'Home'),
      (Icons.view_column_outlined, 'Compare'),
      (Icons.cell_tower, 'Stations'),
    ];
    return Material(
      color: look.card,
      shape: Border(top: BorderSide(color: look.line)),
      child: SafeArea(
        top: false,
        child: Row(children: [
          for (final (index, (icon, name)) in tabs.indexed)
            Expanded(
              child: Semantics(
                selected: index == current,
                button: true,
                child: InkWell(
                  onTap: () => onTap(index),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(mainAxisSize: MainAxisSize.min, spacing: 2, children: [
                      Icon(icon, color: index == current ? look.action : look.soft),
                      Text(name,
                          textScaler: TextScaler.noScaling,
                          style: textStyle(index == current ? look.action : look.soft,
                              size: 12, weight: index == current ? bold : FontWeight.w400)),
                    ]),
                  ),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}
