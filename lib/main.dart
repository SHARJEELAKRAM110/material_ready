import 'package:flutter/semantics.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import 'src/checker.dart';
import 'src/home_page.dart';
import 'src/theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Flutter web draws to a canvas; this keeps the page readable to screen
  // readers without the user having to switch it on.
  SemanticsBinding.instance.ensureSemantics();
  runApp(App(checker: Checker(http.Client())));
}

class App extends StatelessWidget {
  const App({super.key, required this.checker});

  final Checker checker;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: appName,
    debugShowCheckedModeBanner: false,
    theme: buildTheme(),
    home: HomePage(checker: checker),
  );
}
