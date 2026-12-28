import 'package:material_ui/material_ui.dart';

import 'checker.dart';
import 'layout.dart';
import 'pubspec_parser.dart';
import 'result_view.dart';
import 'theme.dart';

const examplePubspec = '''
name: my_shop
dependencies:
  flutter:
    sdk: flutter
  go_router: ^18.0.0
  google_fonts: ^9.0.0
  fl_chart: ^1.0.0
  dio: ^5.0.0
  flutter_riverpod: ^3.0.0
  table_calendar: ^3.0.0
  path_provider: ^2.1.0
  url_launcher: ^6.3.0
  cached_network_image: ^3.4.0
  flutter_svg: ^2.0.0
  shop_design_system:
    git: https://example.com/shop_design_system.git
  video_player: ^2.10.0
  sign_in_with_apple: ^8.0.0
  shared_preferences: ^2.5.0
  package_info_plus: ^10.0.0
  connectivity_plus: ^7.0.0
''';

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.checker});

  final Checker checker;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _input = TextEditingController();
  String? _error;
  Report? _report;
  ({int done, int total})? _progress;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    final List<Dependency> deps;
    try {
      deps = parsePubspec(_input.text);
    } on FormatException catch (e) {
      setState(() => _error = e.message);
      return;
    }
    setState(() {
      _error = null;
      _progress = (done: 0, total: deps.length);
    });
    final report = await widget.checker.checkAll(
      deps,
      onProgress: (done) {
        if (mounted) {
          setState(() => _progress = (done: done, total: deps.length));
        }
      },
    );
    if (!mounted) return;
    setState(() {
      _progress = null;
      _report = report;
    });
  }

  @override
  Widget build(BuildContext context) {
    final report = _report;
    if (report != null) {
      return ResultView(
        report: report,
        onReset: () => setState(() => _report = null),
      );
    }
    final progress = _progress;
    return Scaffold(
      backgroundColor: blue,
      body: LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: box.maxHeight),
            child: Band(
              color: blue,
              vertical: 20,
              child: DefaultTextStyle.merge(
                style: const TextStyle(color: Colors.white),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(appName, style: sans(20, weight: FontWeight.w700)),
                    const SizedBox(height: 56),
                    TwoColumns(
                      gap: 64,
                      left: _intro(),
                      right: progress == null
                          ? _form()
                          : _Progress(progress.done, progress.total),
                    ),
                    const SizedBox(height: 40),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _intro() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Semantics(
        headingLevel: 1,
        child: Text(
          'Are your Flutter packages ready for the new Material?',
          style: sans(
            44,
            weight: FontWeight.w600,
            height: 1.08,
            tracking: -0.02,
          ),
        ),
      ),
      const SizedBox(height: 20),
      Text(
        'Flutter 3.50 deprecated the built-in Material and Cupertino '
        'libraries. See which of your packages have moved to material_ui and '
        'cupertino_ui.',
        style: sans(17),
      ),
      const SizedBox(height: 16),
      Text(
        'Your pubspec stays in your browser. We only ask pub.dev for the '
        'packages it names.',
        style: sans(17),
      ),
    ],
  );

  Widget _form() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('Paste your pubspec.yaml', style: sans(18, weight: FontWeight.w600)),
      const SizedBox(height: 12),
      Semantics(
        label: 'pubspec.yaml',
        child: TextField(
          controller: _input,
          minLines: 12,
          maxLines: 12,
          autocorrect: false,
          enableSuggestions: false,
          style: const TextStyle(
            fontFamily: 'monospace',
            fontSize: 16,
            height: 1.4,
            color: ink,
          ),
          decoration: InputDecoration(
            filled: true,
            fillColor: Colors.white,
            hintText: 'dependencies:\n  go_router: ^18.0.0',
            hintStyle: const TextStyle(color: muted),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide.none,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: orange, width: 3),
            ),
          ),
        ),
      ),
      if (_error case final error?) ...[
        const SizedBox(height: 12),
        Semantics(
          liveRegion: true,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: orange,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              error,
              style: sans(16, weight: FontWeight.w500, color: ink),
            ),
          ),
        ),
      ],
      const SizedBox(height: 16),
      Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          FilledButton(
            style: whiteButton,
            onPressed: _check,
            child: const Text('Check packages'),
          ),
          OutlinedButton(
            style: outlineButton,
            onPressed: () => setState(() {
              _input.text = examplePubspec;
              _error = null;
            }),
            child: const Text('Use an example'),
          ),
        ],
      ),
    ],
  );
}

class _Progress extends StatelessWidget {
  const _Progress(this.done, this.total);

  final int done, total;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Semantics(
        liveRegion: true,
        child: Text(
          'Checked $done of $total packages',
          style: sans(22, weight: FontWeight.w600),
        ),
      ),
      const SizedBox(height: 16),
      LinearProgressIndicator(
        value: done / total,
        minHeight: 12,
        borderRadius: BorderRadius.circular(6),
        color: Colors.white,
        backgroundColor: deepBlue,
      ),
      const SizedBox(height: 16),
      Text(
        'We read each package’s code, so large ones take a few seconds.',
        style: sans(16),
      ),
    ],
  );
}
