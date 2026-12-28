import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'theme.dart';

final whiteButton = FilledButton.styleFrom(
  backgroundColor: Colors.white,
  foregroundColor: blue,
);
final outlineButton = OutlinedButton.styleFrom(
  foregroundColor: Colors.white,
  side: const BorderSide(color: Colors.white, width: 2),
);

/// A full-width strip of colour with its content centred.
class Band extends StatelessWidget {
  const Band({
    super.key,
    required this.color,
    required this.child,
    this.vertical = 64,
  });

  final Color color;
  final double vertical;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    color: color,
    width: double.infinity,
    padding: EdgeInsets.symmetric(
      vertical: vertical,
      horizontal: max(16, MediaQuery.sizeOf(context).width * 0.05),
    ),
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 1160),
      child: SizedBox(width: double.infinity, child: child),
    ),
  );
}

/// Side by side when there's room, stacked when there isn't.
class TwoColumns extends StatelessWidget {
  const TwoColumns({
    super.key,
    required this.left,
    required this.right,
    this.gap = 48,
    this.center = false,
  });

  final Widget left, right;
  final double gap;
  final bool center;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => box.maxWidth < 800
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              left,
              SizedBox(height: gap * 0.75),
              right,
            ],
          )
        : Row(
            crossAxisAlignment: center
                ? CrossAxisAlignment.center
                : CrossAxisAlignment.start,
            children: [
              Expanded(child: left),
              SizedBox(width: gap),
              Expanded(child: right),
            ],
          ),
  );
}
