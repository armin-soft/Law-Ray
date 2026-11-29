import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Use local available width, including the user's font scale, not device names.
int adaptiveColumns(
  BuildContext context,
  double width, {
  required double minimumWidth,
  int maximum = 4,
  double spacing = 12,
}) {
  final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
  return math.max(
    1,
    math.min(
      maximum,
      ((width + spacing) / (minimumWidth * scale + spacing)).floor(),
    ),
  );
}

double adaptiveItemWidth(
  BuildContext context,
  double width, {
  required double minimumWidth,
  int maximum = 4,
  double spacing = 12,
}) {
  final count = adaptiveColumns(
    context,
    width,
    minimumWidth: minimumWidth,
    maximum: maximum,
    spacing: spacing,
  );
  return (width - (count - 1) * spacing) / count;
}

/// Stack unrelated labels/actions before either becomes too narrow to read.
class AdaptivePair extends StatelessWidget {
  const AdaptivePair({
    super.key,
    required this.primary,
    required this.secondary,
    this.minimumWidth = 440,
    this.spacing = 12,
  });
  final Widget primary, secondary;
  final double minimumWidth, spacing;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
      if (constraints.maxWidth < minimumWidth * scale) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            primary,
            SizedBox(height: spacing),
            secondary,
          ],
        );
      }
      return Row(
        children: [
          Expanded(child: primary),
          SizedBox(width: spacing),
          Flexible(child: secondary),
        ],
      );
    },
  );
}
