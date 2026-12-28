import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/link.dart';

import 'checker.dart';
import 'layout.dart';
import 'share_card.dart';
import 'theme.dart';
import 'tiles.dart';

final _guide = Uri.parse(
  'https://docs.flutter.dev/release/breaking-changes/material-ui-and-cupertino-ui',
);

class ResultView extends StatelessWidget {
  const ResultView({super.key, required this.report, required this.onReset});

  final Report report;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final notReady = report.withStatus(Status.notReady);
    final unknown = report.withStatus(Status.unknown);
    return Scaffold(
      body: SelectionArea(
        child: SingleChildScrollView(
          child: Column(
            children: [
              _Hero(report: report, onReset: onReset),
              if (notReady.isNotEmpty || unknown.isNotEmpty)
                Band(
                  color: Colors.white,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (notReady.isNotEmpty) _NotReady(notReady),
                      if (notReady.isNotEmpty && unknown.isNotEmpty)
                        const SizedBox(height: 48),
                      if (unknown.isNotEmpty) _Unknown(unknown),
                    ],
                  ),
                ),
              if (report.ready > 0) _Ready(report),
              Band(
                color: ink,
                vertical: 32,
                child: DefaultTextStyle.merge(
                  style: sans(14, color: Colors.white),
                  child: const TwoColumns(
                    left: Text(
                      'We check whether the latest release of each package you '
                      'list imports the old libraries. An import doesn’t '
                      'always break your app, and we don’t check the packages '
                      'your packages use.',
                    ),
                    right: Text(
                      'Community project, not affiliated with Google or '
                      'Flutter.',
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String headline(Report report) {
  final old = report.withStatus(Status.notReady);
  final unknown = report.withStatus(Status.unknown).length;
  if (old.isEmpty) {
    return unknown == 0
        ? 'Every package is ready'
        : 'Every package we could check is ready';
  }
  const words = [
    'One', 'Two', 'Three', 'Four', 'Five', 'Six', 'Seven', 'Eight', 'Nine', //
  ];
  final count = old.length <= 9 ? words[old.length - 1] : '${old.length}';
  final library = old.any((p) => p.usesOldMaterial) ? 'Material' : 'Cupertino';
  return old.length == 1
      ? 'One package still uses the old $library'
      : '$count packages still use the old $library';
}

String summary(Report report) {
  final total = report.packages.length;
  final unknown = report.withStatus(Status.unknown).length;
  final updates = report.needUpdate;
  return [
    '${report.ready} of your $total ${total == 1 ? 'package' : 'packages'} '
        '${report.ready == 1 ? 'is' : 'are'} ready for material_ui and '
        'cupertino_ui.',
    if (updates > 0)
      '$updates of those ${updates == 1 ? 'needs' : 'need'} an update in your '
          'pubspec first.',
    if (unknown > 0) '$unknown couldn’t be checked.',
  ].join(' ');
}

class _Hero extends StatelessWidget {
  const _Hero({required this.report, required this.onReset});

  final Report report;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return Band(
      color: blue,
      vertical: 20,
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: Colors.white),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(appName, style: sans(20, weight: FontWeight.w700)),
            const SizedBox(height: 40),
            TwoColumns(
              gap: 64,
              center: true,
              left: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${report.percent}%',
                      style: sans(
                        (width * 0.15).clamp(112, 190),
                        weight: FontWeight.w700,
                        height: 0.95,
                        tracking: -0.06,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Semantics(
                    headingLevel: 1,
                    child: Text(
                      headline(report),
                      style: sans(
                        (width * 0.034).clamp(32, 44),
                        weight: FontWeight.w600,
                        height: 1.08,
                        tracking: -0.02,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(summary(report), style: sans(17)),
                  const SizedBox(height: 28),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      FilledButton(
                        style: whiteButton,
                        onPressed: () => showShareCard(context, report),
                        child: const Text('Share result'),
                      ),
                      OutlinedButton(
                        style: outlineButton,
                        onPressed: onReset,
                        child: const Text('Check another pubspec'),
                      ),
                    ],
                  ),
                ],
              ),
              right: LayoutBuilder(
                builder: (context, box) => GridView(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  clipBehavior: Clip.none,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: ((box.maxWidth + 10) / 108).floor().clamp(
                      3,
                      4,
                    ),
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    mainAxisExtent: 104,
                  ),
                  children: [for (final p in report.packages) PackageTile(p)],
                ),
              ),
            ),
            const SizedBox(height: 48),
          ],
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text, {this.level = 2});

  final String text;
  final int level;

  @override
  Widget build(BuildContext context) => Semantics(
    headingLevel: level,
    child: Text(
      text,
      style: level == 2
          ? sans(32, weight: FontWeight.w600, height: 1.1, tracking: -0.02)
          : sans(18, weight: FontWeight.w600),
    ),
  );
}

class _TextLink extends StatelessWidget {
  const _TextLink(this.text, this.uri, {this.weight = FontWeight.w400});

  final String text;
  final Uri uri;
  final FontWeight weight;

  @override
  Widget build(BuildContext context) => Link(
    uri: uri,
    target: LinkTarget.blank,
    builder: (context, open) => InkWell(
      onTap: open,
      child: Text(
        text,
        style: sans(
          16,
          weight: weight,
          color: blue,
        ).copyWith(decoration: TextDecoration.underline, decorationColor: blue),
      ),
    ),
  );
}

Uri _pub(String name) => Uri.https('pub.dev', '/packages/$name');

class _NotReady extends StatelessWidget {
  const _NotReady(this.packages);

  final List<PackageResult> packages;

  static String _advice(PackageResult p) => p.preRelease == null
      ? 'No migrated release yet. Test it with the bridge.'
      : 'Try pre-release ${p.preRelease}, which uses the new libraries.';

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _Heading('Not ready'),
        const SizedBox(height: 8),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Text(
            'These may still work through Flutter’s compatibility bridge. '
            'Test the screens that use them in debug mode before you migrate.',
            style: sans(16),
          ),
        ),
        const SizedBox(height: 4),
        _TextLink('Read about the bridge', _guide),
        const SizedBox(height: 24),
        if (box.maxWidth < 700)
          for (final p in packages) _stacked(p)
        else
          Table(
            columnWidths: const {
              0: FlexColumnWidth(24),
              1: FlexColumnWidth(16),
              2: FlexColumnWidth(30),
              3: FlexColumnWidth(30),
            },
            children: [
              TableRow(
                decoration: const BoxDecoration(
                  border: Border(bottom: BorderSide(color: ink, width: 2)),
                ),
                children: [
                  for (final t in [
                    'Package',
                    'Latest version',
                    'What we found',
                    'What to do',
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 16, bottom: 10),
                      child: Text(
                        t,
                        style: sans(14, weight: FontWeight.w500, color: muted),
                      ),
                    ),
                ],
              ),
              for (final p in packages)
                TableRow(
                  decoration: _line,
                  children: [
                    for (final cell in [
                      Align(
                        alignment: Alignment.topLeft,
                        child: _TextLink(
                          p.name,
                          _pub(p.name),
                          weight: FontWeight.w600,
                        ),
                      ),
                      Text(p.version!, style: sans(16)),
                      Text(p.finding, style: sans(16)),
                      Text(_advice(p), style: sans(16)),
                    ])
                      Padding(
                        padding: const EdgeInsets.fromLTRB(0, 18, 16, 18),
                        child: cell,
                      ),
                  ],
                ),
            ],
          ),
      ],
    ),
  );

  static const _line = BoxDecoration(
    border: Border(bottom: BorderSide(color: Color(0xFFD5D9E4))),
  );

  Widget _stacked(PackageResult p) => Container(
    width: double.infinity,
    decoration: _line,
    padding: const EdgeInsets.symmetric(vertical: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 12,
          children: [
            _TextLink(p.name, _pub(p.name), weight: FontWeight.w600),
            Text(p.version!, style: sans(16, color: muted)),
          ],
        ),
        const SizedBox(height: 4),
        Text('${p.finding}.', style: sans(16)),
        Text(_advice(p), style: sans(16)),
      ],
    ),
  );
}

class _Unknown extends StatelessWidget {
  const _Unknown(this.packages);

  final List<PackageResult> packages;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const _Heading('Unknown'),
      const SizedBox(height: 8),
      Text(
        'To check one yourself, search its code for '
        'package:flutter/material.dart and package:flutter/cupertino.dart.',
        style: sans(16),
      ),
      const SizedBox(height: 16),
      for (final p in packages)
        Container(
          width: double.infinity,
          decoration: _NotReady._line,
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Wrap(
            spacing: 24,
            children: [
              Text(p.name, style: sans(16, weight: FontWeight.w600)),
              Text(p.reason!, style: sans(16)),
            ],
          ),
        ),
    ],
  );
}

class _Ready extends StatelessWidget {
  const _Ready(this.report);

  final Report report;

  @override
  Widget build(BuildContext context) {
    final moved = report.withStatus(Status.moved);
    final none = report.withStatus(Status.notAffected);
    final lists = [
      if (moved.isNotEmpty) _list('Moved to the new packages', moved),
      if (none.isNotEmpty) _list('Don’t use Material or Cupertino', none),
    ];
    return Band(
      color: paleBlue,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _Heading('Ready'),
          const SizedBox(height: 32),
          if (lists.length == 2)
            TwoColumns(gap: 64, left: lists[0], right: lists[1])
          else
            lists.single,
        ],
      ),
    );
  }

  Widget _list(String title, List<PackageResult> packages) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _Heading(title, level: 3),
      const SizedBox(height: 8),
      for (final p in packages)
        Container(
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: Color(0xFFB9C6F5))),
          ),
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(p.name, style: sans(16, weight: FontWeight.w600)),
              ),
              const SizedBox(width: 16),
              Flexible(
                child: Text(
                  p.blockedBy == null
                      ? p.version!
                      : 'Update to ${p.version} (yours: ${p.blockedBy})',
                  textAlign: TextAlign.end,
                  style: sans(16),
                ),
              ),
            ],
          ),
        ),
    ],
  );
}
