import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'adaptive.dart';

/// Shared visual roles. Gold is an accent, never small body text on white.
abstract final class StudioColors {
  static const ink = Color(0xFF192E38);
  static const navy = Color(0xFF142C35);
  static const jade = Color(0xFF176650);
  static const canvas = Color(0xFFF5F5F0);
  static const line = Color(0xFFDFE4DE);
  static const muted = Color(0xFF586B68);
  static const mint = Color(0xFFE4EFE7);
  static const gold = Color(0xFFECD4A3);
  static const onDark = Color(0xFFCDDDD7);
}

class WorkspaceIdentity extends StatelessWidget {
  const WorkspaceIdentity({
    super.key,
    required this.title,
    required this.subtitle,
    required this.onProfile,
  });
  final String title, subtitle;
  final VoidCallback onProfile;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 12,
                  color: StudioColors.muted,
                  height: 1.8,
                ),
              ),
              const SizedBox(height: 4),
              Semantics(
                header: true,
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 24,
                    height: 1.6,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -.5,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        IconButton.filledTonal(
          tooltip: 'ویرایش نام و هدف مطالعه',
          onPressed: onProfile,
          style: IconButton.styleFrom(
            backgroundColor: StudioColors.mint,
            foregroundColor: StudioColors.jade,
            minimumSize: const Size(48, 48),
          ),
          icon: const Icon(Icons.person_outline_rounded),
        ),
      ],
    ),
  );
}

/// An editorial action surface, not a decorative billboard or fabricated chart.
class WorkspaceHero extends StatelessWidget {
  const WorkspaceHero({
    super.key,
    required this.eyebrow,
    required this.title,
    required this.description,
    this.actions = const [],
  });
  final String eyebrow, title, description;
  final List<Widget> actions;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final spacious =
          c.maxWidth >= 620 && MediaQuery.textScalerOf(context).scale(1) <= 1.4;
      final copy = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Icon(
                Icons.auto_stories_outlined,
                size: 17,
                color: StudioColors.gold,
              ),
              Text(
                eyebrow,
                style: const TextStyle(
                  color: StudioColors.gold,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  height: 1.8,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: TextStyle(
              color: Colors.white,
              fontSize: spacious ? 30 : 24,
              fontWeight: FontWeight.w700,
              height: 1.6,
              letterSpacing: -.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            description,
            style: const TextStyle(
              color: StudioColors.onDark,
              fontSize: 14,
              height: 1.9,
            ),
          ),
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 20),
            Wrap(spacing: 12, runSpacing: 10, children: actions),
          ],
        ],
      );
      return Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: StudioColors.navy,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: ExcludeSemantics(
                child: CustomPaint(painter: _EditorialLines()),
              ),
            ),
            Padding(
              padding: EdgeInsets.all(spacious ? 28 : 22),
              child: spacious
                  ? Row(
                      children: [
                        Expanded(flex: 3, child: copy),
                        const SizedBox(width: 28),
                        const Expanded(
                          child: AspectRatio(
                            aspectRatio: 1,
                            child: ExcludeSemantics(
                              child: CustomPaint(painter: _LegalEmblem()),
                            ),
                          ),
                        ),
                      ],
                    )
                  : copy,
            ),
          ],
        ),
      );
    },
  );
}

class _EditorialLines extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0x0CFFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (var i = 0; i < 4; i++)
      canvas.drawCircle(
        Offset(size.width + 24, size.height + 36),
        120 + i * 44,
        paint,
      );
    canvas.drawLine(
      Offset(0, size.height - 1),
      Offset(size.width, size.height - 1),
      Paint()
        ..color = const Color(0xFFA8C9AF)
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(covariant _EditorialLines oldDelegate) => false;
}

/// Original geometric decoration; deliberately has no data/progress semantics.
class _LegalEmblem extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final r = math.min(size.width, size.height) * .43;
    final line = Paint()
      ..color = const Color(0xFF8DAE9E)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawCircle(center, r, line);
    canvas.drawCircle(center, r * .82, line..color = const Color(0xFF36575C));
    final gold = Paint()
      ..color = StudioColors.gold
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      center + Offset(0, -r * .48),
      center + Offset(0, r * .43),
      gold,
    );
    canvas.drawLine(
      center + Offset(-r * .48, -r * .22),
      center + Offset(r * .48, -r * .22),
      gold,
    );
    for (final direction in [-1.0, 1.0]) {
      final pivot = center + Offset(direction * r * .4, -r * .22);
      final bowl = pivot + Offset(0, r * .38);
      canvas.drawLine(pivot, bowl + Offset(-r * .2, 0), gold);
      canvas.drawLine(pivot, bowl + Offset(r * .2, 0), gold);
      canvas.drawArc(
        Rect.fromCenter(center: bowl, width: r * .4, height: r * .24),
        0,
        math.pi,
        false,
        gold,
      );
    }
    canvas.drawLine(
      center + Offset(-r * .25, r * .46),
      center + Offset(r * .25, r * .46),
      gold,
    );
    canvas.drawCircle(
      center + Offset(0, -r * .56),
      3,
      Paint()..color = StudioColors.gold,
    );
  }

  @override
  bool shouldRepaint(covariant _LegalEmblem oldDelegate) => false;
}

class WorkspaceHeading extends StatelessWidget {
  const WorkspaceHeading(this.title, {super.key, this.subtitle, this.trailing});
  final String title;
  final String? subtitle;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) {
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w700,
              height: 1.7,
            ),
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 4),
          Text(
            subtitle!,
            style: const TextStyle(
              color: StudioColors.muted,
              fontSize: 13,
              height: 1.9,
            ),
          ),
        ],
      ],
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: trailing == null
          ? heading
          : AdaptivePair(
              minimumWidth: 520,
              primary: heading,
              secondary: trailing!,
            ),
    );
  }
}

class WorkspaceToolCard extends StatefulWidget {
  const WorkspaceToolCard({
    super.key,
    required this.title,
    required this.description,
    required this.detail,
    required this.icon,
    required this.onTap,
    this.color = StudioColors.jade,
  });
  final String title, description, detail;
  final IconData icon;
  final VoidCallback? onTap;
  final Color color;
  @override
  State<WorkspaceToolCard> createState() => _WorkspaceToolCardState();
}

class _WorkspaceToolCardState extends State<WorkspaceToolCard> {
  bool hovered = false, focused = false;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final compact =
          c.maxWidth < 210 && MediaQuery.textScalerOf(context).scale(1) < 1.5;
      final active = hovered || focused;
      return Semantics(
        button: true,
        enabled: widget.onTap != null,
        child: AnimatedContainer(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 160),
          constraints: BoxConstraints(minHeight: compact ? 180 : 220),
          decoration: BoxDecoration(
            color: active ? const Color(0xFFF0F6F1) : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: active ? StudioColors.jade : StudioColors.line,
              width: active ? 1.5 : 1,
            ),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: widget.onTap,
              onHover: (v) => setState(() => hovered = v),
              onFocusChange: (v) => setState(() => focused = v),
              child: Padding(
                padding: EdgeInsets.all(compact ? 16 : 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: widget.color.withValues(alpha: .08),
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: Icon(
                            widget.icon,
                            color: widget.color,
                            size: 23,
                          ),
                        ),
                        const Spacer(),
                        const Icon(
                          Icons.north_west_rounded,
                          size: 17,
                          color: StudioColors.muted,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      widget.title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        height: 1.8,
                      ),
                    ),
                    if (!compact) ...[
                      const SizedBox(height: 6),
                      Text(
                        widget.description,
                        style: const TextStyle(
                          fontSize: 13,
                          height: 1.9,
                          color: StudioColors.muted,
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Text(
                      widget.detail,
                      style: const TextStyle(
                        fontSize: 12,
                        height: 1.9,
                        fontWeight: FontWeight.w500,
                        color: StudioColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

class WorkspaceGrid extends StatelessWidget {
  const WorkspaceGrid({
    super.key,
    required this.children,
    this.minimumWidth = 220,
    this.maximum = 3,
  });
  final List<Widget> children;
  final double minimumWidth;
  final int maximum;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final width = adaptiveItemWidth(
        context,
        c.maxWidth,
        minimumWidth: minimumWidth,
        maximum: maximum,
        spacing: 12,
      );
      return Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          for (final child in children) SizedBox(width: width, child: child),
        ],
      );
    },
  );
}

class WorkspaceMetric extends StatelessWidget {
  const WorkspaceMetric({
    super.key,
    required this.value,
    required this.label,
    required this.icon,
  });
  final String value, label;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 28,
            height: 1.4,
            fontWeight: FontWeight.w700,
            color: StudioColors.ink,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            height: 1.8,
            color: StudioColors.muted,
          ),
        ),
      ],
    ),
  );
}

class WorkspaceMetricStrip extends StatelessWidget {
  const WorkspaceMetricStrip({super.key, required this.children});
  final List<WorkspaceMetric> children;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final stacked =
          MediaQuery.textScalerOf(context).scale(1) > 1.5 || c.maxWidth < 280;
      return Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: StudioColors.line),
        ),
        child: stacked
            ? Column(
                children: [
                  for (var i = 0; i < children.length; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Icon(
                            children[i].icon,
                            color: StudioColors.jade,
                            size: 20,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              children[i].label,
                              style: const TextStyle(fontSize: 13, height: 1.9),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            children[i].value,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              )
            : IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < children.length; i++) ...[
                      if (i > 0)
                        const VerticalDivider(
                          width: 1,
                          indent: 20,
                          endIndent: 20,
                        ),
                      Expanded(child: children[i]),
                    ],
                  ],
                ),
              ),
      );
    },
  );
}
