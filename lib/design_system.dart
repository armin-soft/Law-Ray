import 'package:flutter/material.dart';
import 'adaptive.dart';

/// Shared surfaces sized by available space, never by a device model.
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
  Widget build(BuildContext context) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [Color(0xFF123F34), Color(0xFF246651)],
      ),
      borderRadius: BorderRadius.circular(28),
    ),
    child: Stack(
      children: [
        const Positioned(
          left: -32,
          bottom: -54,
          child: ExcludeSemantics(
            child: Icon(
              Icons.balance_rounded,
              size: 240,
              color: Color(0x0FFFFFFF),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.all(
            MediaQuery.sizeOf(context).width < 400 ? 22 : 30,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Image.asset(
                      'assets/branding/brand-mark.png',
                      width: 34,
                      height: 34,
                      excludeFromSemantics: true,
                    ),
                  ),
                  Text(
                    eyebrow,
                    style: const TextStyle(
                      color: Color(0xFFF2DEB3),
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      height: 1.8,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  height: 1.65,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                description,
                style: const TextStyle(
                  color: Color(0xFFDFECE4),
                  fontSize: 15,
                  height: 1.95,
                ),
              ),
              if (actions.isNotEmpty) ...[
                const SizedBox(height: 24),
                Wrap(spacing: 12, runSpacing: 12, children: actions),
              ],
            ],
          ),
        ),
      ],
    ),
  );
}

class WorkspaceHeading extends StatelessWidget {
  const WorkspaceHeading(this.title, {super.key, this.subtitle, this.trailing});
  final String title;
  final String? subtitle;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 18),
    child: AdaptivePair(
      minimumWidth: 520,
      primary: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                height: 1.7,
              ),
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(
              subtitle!,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 14,
                height: 1.9,
              ),
            ),
          ],
        ],
      ),
      secondary: trailing ?? const SizedBox.shrink(),
    ),
  );
}

class WorkspaceToolCard extends StatelessWidget {
  const WorkspaceToolCard({
    super.key,
    required this.title,
    required this.description,
    required this.detail,
    required this.icon,
    required this.onTap,
    this.color = const Color(0xFF1B604B),
  });
  final String title, description, detail;
  final IconData icon;
  final VoidCallback? onTap;
  final Color color;
  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: .09),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(icon, color: color, size: 24),
                ),
                const Spacer(),
                Icon(
                  Icons.arrow_back_rounded,
                  size: 18,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ],
            ),
            const SizedBox(height: 18),
            Text(
              title,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                height: 1.8,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              description,
              style: TextStyle(
                fontSize: 14,
                height: 1.9,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              detail,
              style: TextStyle(
                fontSize: 13,
                height: 1.8,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    ),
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
        spacing: 16,
      );
      return Wrap(
        spacing: 16,
        runSpacing: 16,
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
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: Theme.of(context).dividerColor),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 22, color: Theme.of(context).colorScheme.primary),
        const SizedBox(height: 14),
        Text(
          value,
          style: const TextStyle(
            fontSize: 26,
            height: 1.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 14,
            height: 1.8,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    ),
  );
}
