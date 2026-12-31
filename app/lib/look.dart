/// Colours: the same names and values as the website's globals.css.
library;

import 'package:flutter/widgets.dart';

const ink = Color(0xFF20174F);
const fur = Color(0xFFFFFFFF); // the weasel stays white in both themes
const pink = Color(0xFFFF86B8);

class Palette {
  const Palette({
    required this.dark, required this.page, required this.card, required this.muted,
    required this.text, required this.soft, required this.line, required this.action,
    required this.onAction, required this.land, required this.borders, required this.nightCard,
    required this.levels, required this.noData,
  });
  final bool dark;
  final Color page, card, muted, text, soft, line, action, onAction, land, borders, nightCard, noData;
  final List<Color> levels;

  Color level(int? index) => index == null ? noData : levels[index];
  Color get tailTip => dark ? pink : ink;

  /// Chart cards are dark in both themes.
  Palette get night => Palette(
        dark: true, page: page, card: nightCard, muted: muted, text: const Color(0xFFFFFFFF),
        soft: const Color(0xFFC9C3EE), line: const Color(0xFF3F3578), action: action,
        onAction: onAction, land: land, borders: borders, nightCard: nightCard,
        levels: levels, noData: noData,
      );
}

const lightPalette = Palette(
  dark: false, page: Color(0xFFB4BFFF), card: Color(0xFFFFFFFF), muted: Color(0xFFECEEFF),
  text: ink, soft: Color(0xFF4A4180), line: Color(0xFFD5DAFF), action: ink,
  onAction: Color(0xFFFFFFFF), land: Color(0xFFDDE1FF), borders: Color(0xFFFFFFFF),
  nightCard: ink, noData: Color(0xFF8A86A8),
  levels: [
    Color(0xFF1E9E5A), Color(0xFF8DBF3F), Color(0xFFF0C419),
    Color(0xFFF08A24), Color(0xFFD93A2B), Color(0xFF7E1F2F),
  ],
);

const darkPalette = Palette(
  dark: true, page: Color(0xFF17113D), card: Color(0xFF241B57), muted: Color(0xFF32286F),
  text: Color(0xFFF3F1FF), soft: Color(0xFFBDB5EA), line: Color(0xFF41367F),
  action: Color(0xFFFF9CC6), onAction: ink, land: Color(0xFF3B3078), borders: Color(0xFF241B57),
  nightCard: Color(0xFF0F0A2C), noData: Color(0xFF9D96C8),
  levels: [
    Color(0xFF3CC47C), Color(0xFFA9D65C), Color(0xFFF5D04A),
    Color(0xFFF79D45), Color(0xFFF0604F), Color(0xFFB8475A),
  ],
);

/// Hands the palette, and the matching text style, to everything below it.
class Look extends InheritedWidget {
  Look({super.key, required this.palette, required Widget child})
      : super(child: DefaultTextStyle(style: textStyle(palette.text), child: child));
  final Palette palette;

  static Palette of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<Look>()!.palette;

  @override
  bool updateShouldNotify(Look old) => old.palette != palette;
}

TextStyle textStyle(Color color, {double size = 16, FontWeight weight = FontWeight.w400, double? height}) =>
    TextStyle(
      fontFamily: 'Fredoka', color: color, fontSize: size, fontWeight: weight,
      height: height ?? 1.45, decoration: TextDecoration.none, letterSpacing: 0,
    );

const medium = FontWeight.w500;
const bold = FontWeight.w600;
