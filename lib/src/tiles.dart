import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'checker.dart';
import 'theme.dart';

/// One package as a block: flat when ready, knocked loose when not.
class PackageTile extends StatelessWidget {
  const PackageTile(this.package, {super.key, this.labelled = true});

  final PackageResult package;
  final bool labelled;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final radius = labelled ? 8.0 : box.maxWidth * 0.12;
      final small = box.maxWidth < 115;
      final status = package.status;
      final loose = status == Status.notReady;
      final unknown = status == Status.unknown;
      final tile = CustomPaint(
        painter: unknown ? _Dashes(radius) : null,
        child: Container(
          padding: labelled ? EdgeInsets.all(small ? 8 : 12) : null,
          decoration: unknown
              ? null
              : BoxDecoration(
                  color: loose ? orange : Colors.white,
                  borderRadius: BorderRadius.circular(radius),
                  boxShadow: loose
                      ? [
                          BoxShadow(
                            color: deepBlue,
                            offset: Offset(0, labelled ? 5 : radius * 0.8),
                          ),
                        ]
                      : null,
                ),
          child: labelled
              ? _label(loose, unknown, small ? 13 : 14)
              : const SizedBox.expand(),
        ),
      );
      return loose
          ? Transform.rotate(angle: (labelled ? 5 : 9) * pi / 180, child: tile)
          : tile;
    },
  );

  Widget _label(bool loose, bool unknown, double fontSize) {
    final color = loose
        ? ink
        : unknown
        ? Colors.white
        : blue;
    // Zero-width spaces let long names wrap after an underscore.
    final name = package.name.replaceAll('_', '_\u200B');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Text(
            name,
            semanticsLabel: package.name,
            overflow: TextOverflow.fade,
            style: sans(
              fontSize,
              weight: FontWeight.w600,
              height: 1.25,
              color: color,
            ),
          ),
        ),
        if (loose || unknown)
          Text(
            loose ? 'Not ready' : 'Unknown',
            style: sans(
              fontSize,
              weight: FontWeight.w500,
              height: 1.25,
              color: color,
            ),
          ),
      ],
    );
  }
}

class _Dashes extends CustomPainter {
  const _Dashes(this.radius);

  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = max(2.0, radius / 4);
    final outline = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(stroke / 2),
          Radius.circular(radius),
        ),
      );
    final paint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    for (final metric in outline.computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += stroke * 5) {
        canvas.drawPath(metric.extractPath(at, at + stroke * 3), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_Dashes old) => old.radius != radius;
}
