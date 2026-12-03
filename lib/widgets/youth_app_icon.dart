import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';

class YouthAppIcon extends StatelessWidget {
  const YouthAppIcon({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.semanticLabel,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final compact = textScale > 1.30;
    final iconExtent = compact ? 40.0 : 44.0;
    final iconSize = compact ? 21.0 : 23.0;

    // A compact, flat tile: the icon chip carries the colour, the label sits
    // under it, and there is no card or shadow around each tile.
    return Semantics(
      button: true,
      label: semanticLabel ?? label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.start,
            children: [
              Container(
                width: iconExtent,
                height: iconExtent,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  color: AppColors.primaryLight,
                ),
                child: Icon(icon, size: iconSize, color: AppColors.primary),
              ),
              const SizedBox(height: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: AppColors.textPrimary,
                        fontSize: compact ? 10.5 : 11.5,
                        fontWeight: FontWeight.w600,
                        height: 1.18,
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

int youthShortcutColumnCount(BuildContext context) {
  final width = MediaQuery.sizeOf(context).width;
  final textScale = MediaQuery.textScalerOf(context).scale(1);

  if (width < 390 || textScale > 1.18) return 3;
  return 4;
}

double youthShortcutTileHeight(BuildContext context) {
  final textScale = MediaQuery.textScalerOf(context).scale(1);
  return (88 + ((textScale - 1).clamp(0, 2) * 44)).clamp(88, 170).toDouble();
}

SliverGridDelegateWithFixedCrossAxisCount youthShortcutGridDelegate(
  BuildContext context, {
  double mainAxisSpacing = 4,
  double crossAxisSpacing = 4,
}) {
  return SliverGridDelegateWithFixedCrossAxisCount(
    crossAxisCount: youthShortcutColumnCount(context),
    mainAxisSpacing: mainAxisSpacing,
    crossAxisSpacing: crossAxisSpacing,
    mainAxisExtent: youthShortcutTileHeight(context),
  );
}

/// Shortcut grid that shows the first [initialCount] tiles and a
/// "See More" / "See Less" toggle when there are more.
class YouthExpandableGrid extends StatefulWidget {
  const YouthExpandableGrid({
    super.key,
    required this.children,
    this.initialCount,
    this.mainAxisSpacing = 4,
    this.crossAxisSpacing = 4,
  });

  final List<Widget> children;
  /// Tiles shown before "Show all". Defaults to two full rows.
  final int? initialCount;
  final double mainAxisSpacing;
  final double crossAxisSpacing;

  @override
  State<YouthExpandableGrid> createState() => _YouthExpandableGridState();
}

class _YouthExpandableGridState extends State<YouthExpandableGrid> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final total = widget.children.length;
    final initial = widget.initialCount ?? youthShortcutColumnCount(context) * 2;
    final canExpand = total > initial;
    final visible = _expanded || !canExpand ? total : initial;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GridView.builder(
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: youthShortcutGridDelegate(
            context,
            mainAxisSpacing: widget.mainAxisSpacing,
            crossAxisSpacing: widget.crossAxisSpacing,
          ),
          itemCount: visible,
          itemBuilder: (context, index) => widget.children[index],
        ),
        if (canExpand) ...[
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.center,
            child: TextButton.icon(
              onPressed: () => setState(() => _expanded = !_expanded),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.primary,
                textStyle: const TextStyle(fontWeight: FontWeight.w700),
              ),
              icon: Icon(
                _expanded
                    ? Icons.keyboard_arrow_up_rounded
                    : Icons.keyboard_arrow_down_rounded,
              ),
              label: Text(
                _expanded ? 'Show less' : 'Show all (${total - visible} more)',
              ),
            ),
          ),
        ],
      ],
    );
  }
}
