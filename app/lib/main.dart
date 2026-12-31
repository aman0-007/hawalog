import 'package:material_ui/material_ui.dart';

import 'look.dart';
import 'shell.dart';

void main() => runApp(const WheezelApp());

class WheezelApp extends StatelessWidget {
  const WheezelApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Wheezel',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamily: 'Fredoka', colorSchemeSeed: ink),
        // Large system text still fits: it can grow up to 1.3 times.
        builder: (context, child) => MediaQuery.withClampedTextScaling(maxScaleFactor: 1.3, child: child!),
        home: const Shell(),
      );
}
