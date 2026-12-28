import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'checker.dart';
import 'save_png_stub.dart' if (dart.library.js_interop) 'save_png_web.dart';
import 'theme.dart';
import 'tiles.dart';

Future<void> showShareCard(BuildContext context, Report report) =>
    showDialog<void>(context: context, builder: (_) => _ShareDialog(report));

class _ShareDialog extends StatefulWidget {
  const _ShareDialog(this.report);

  final Report report;

  @override
  State<_ShareDialog> createState() => _ShareDialogState();
}

class _ShareDialogState extends State<_ShareDialog> {
  final _card = GlobalKey();
  bool _failed = false;

  Future<void> _download() async {
    try {
      await GoogleFonts.pendingFonts();
      await WidgetsBinding.instance.endOfFrame;
      final bytes = await renderPng(_card);
      savePng(bytes.buffer.asUint8List(), 'moved-yet.png');
      if (mounted) setState(() => _failed = false);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: Colors.white,
    insetPadding: const EdgeInsets.all(16),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 860),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Your share card',
              style: sans(24, weight: FontWeight.w600, height: 1.2),
            ),
            const SizedBox(height: 4),
            Text(
              'It shows your score, not your package names.',
              style: sans(16),
            ),
            const SizedBox(height: 20),
            FittedBox(
              child: RepaintBoundary(
                key: _card,
                child: ShareCard(widget.report),
              ),
            ),
            if (_failed) ...[
              const SizedBox(height: 16),
              Text(
                'The image couldn’t be saved. Try again.',
                style: sans(16, weight: FontWeight.w600),
              ),
            ],
            const SizedBox(height: 20),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                FilledButton(
                  onPressed: _download,
                  child: const Text('Download PNG'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Close'),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

/// Renders the [RepaintBoundary] with [key] at its own size, whatever size
/// it's shown at.
Future<ByteData> renderPng(GlobalKey key) async {
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await boundary.toImage();
  try {
    return (await image.toByteData(format: ui.ImageByteFormat.png))!;
  } finally {
    image.dispose();
  }
}

/// The 1200 × 627 image people post on LinkedIn.
class ShareCard extends StatelessWidget {
  ShareCard(this.report, {super.key, String? site}) : site = site ?? siteHost();

  final Report report;

  /// Where people can check their own packages. Left out when empty.
  final String site;

  @override
  Widget build(BuildContext context) {
    final total = report.packages.length;
    final columns = max(2, sqrt(total).ceil());
    return Container(
      width: 1200,
      height: 627,
      color: blue,
      padding: const EdgeInsets.symmetric(horizontal: 72, vertical: 64),
      child: MediaQuery.withNoTextScaling(
        child: DefaultTextStyle.merge(
          style: const TextStyle(color: Colors.white),
          child: Row(
            children: [
              Expanded(
                // Shrinks to fit if a wider fallback font is used.
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: SizedBox(
                    width: 524,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      spacing: 36,
                      children: [
                        Text(
                          '${report.percent}%',
                          style: sans(
                            report.percent == 100 ? 200 : 216,
                            weight: FontWeight.w700,
                            height: 0.9,
                            tracking: -0.06,
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'of my Flutter packages are ready for the new '
                              'Material',
                              style: sans(
                                46,
                                weight: FontWeight.w600,
                                height: 1.08,
                                tracking: -0.02,
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              '${report.ready} of $total '
                              '${total == 1 ? 'package' : 'packages'}',
                              style: sans(28, height: 1.3),
                            ),
                          ],
                        ),
                        if (site.isNotEmpty)
                          Text(
                            'Check yours: $site',
                            style: sans(
                              26,
                              weight: FontWeight.w600,
                              height: 1.2,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 72),
              ExcludeSemantics(
                child: SizedBox(
                  width: 460,
                  child: GridView.count(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    clipBehavior: Clip.none,
                    crossAxisCount: columns,
                    mainAxisSpacing: 56 / columns,
                    crossAxisSpacing: 56 / columns,
                    children: [
                      for (final p in report.packages)
                        PackageTile(p, labelled: false),
                    ],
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
