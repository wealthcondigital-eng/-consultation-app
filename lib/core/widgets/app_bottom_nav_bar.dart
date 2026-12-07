import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../responsive/app_sizing.dart';
import '../theme/app_colors.dart';
import '../l10n/tr.dart';

/// One destination on the bar.
///
/// Two icons: an outline at rest and a filled one when selected. Weight rather
/// than colour alone is what makes the current tab readable at a glance, and
/// for anyone who cannot separate two hues it is the only signal that works.
@immutable
class AppNavDestination {
  const AppNavDestination({
    required this.label,
    required this.icon,
    IconData? activeIcon,
  }) : activeIcon = activeIcon ?? icon;

  final String label;
  final IconData icon;
  final IconData activeIcon;
}

/// The app's bottom navigation: a floating pane of "liquid glass" whose
/// selected destination is a lens that slides to wherever you tap.
///
/// The same widget on iOS and Android, on purpose — the bar is part of the
/// brand rather than a platform control, and one look on both is the point.
///
///  * **It is glass, not a card.** The page scrolls *under* it (see
///    [AppNavBarHost]) and shows through blurred and colour-boosted, under a
///    thin tint and a bright rim along the top edge where light would catch.
///  * **The selection is one object moving.** A single lens travels between
///    tabs with a small overshoot, so it reads as something liquid settling
///    rather than four tabs changing colour at once.
///  * **The label is only where it is needed.** At rest every tab is an icon;
///    the selected one grows its label — which is also why "Appointments" fits
///    a 320pt phone.
///
/// Generic over the tab type so both roles drive the same widget.
class AppBottomNavBar<T> extends StatelessWidget {
  const AppBottomNavBar({
    super.key,
    required this.destinations,
    required this.current,
    required this.onSelected,
  });

  /// In bar order. Iteration order is draw order, which every Dart map literal
  /// preserves.
  final Map<T, AppNavDestination> destinations;

  final T current;
  final ValueChanged<T> onSelected;

  static const Duration duration = Duration(milliseconds: 340);
  static const Curve curve = Curves.easeOutCubic;

  /// The lens: a touch longer and with a little overshoot, so it lands like a
  /// drop of liquid rather than a block sliding on rails.
  static const Duration lensDuration = Duration(milliseconds: 460);
  static const Curve lensCurve = Cubic(0.3, 1.25, 0.4, 1);

  /// How tall the bar is, margins included — what [AppNavBarHost] lets the
  /// page scroll beneath. Kept next to the paddings it adds up.
  static double heightOf(AppSizing sizing) =>
      _itemHeight(sizing) + sizing.spacingXs * 4;

  static double _itemHeight(AppSizing sizing) => sizing.h(48);

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    final entries = destinations.entries.toList();
    final selectedIndex = entries.indexWhere((entry) => entry.key == current);
    final radius = BorderRadius.circular(sizing.radiusPill);
    final isDark = AppColors.isDark;

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          sizing.spacingSm,
          sizing.spacingXs,
          sizing.spacingSm,
          sizing.spacingXs,
        ),
        child: CustomPaint(
          // The shadow is painted only *outside* the pill. A BoxShadow is drawn
          // under the whole shape too, and through a translucent pane that
          // reads as a grey smudge rather than as glass.
          painter: _OuterShadowPainter(
            radius: sizing.radiusPill,
            isDark: isDark,
          ),
          child: ClipRRect(
            borderRadius: radius,
            child: BackdropFilter(
              // Blur, then boost the colour of what is behind. Blur alone goes
              // grey; real glass keeps the hue of what it sits over.
              filter: ui.ImageFilter.compose(
                outer: const ColorFilter.matrix(_saturate),
                inner: ui.ImageFilter.blur(sigmaX: 24, sigmaY: 24),
              ),
              child: CustomPaint(
                foregroundPainter: _RimPainter(
                  radius: sizing.radiusPill,
                  isDark: isDark,
                  // In light mode white glass over white cards has no edge
                  // of its own; a faint dark line gives it one.
                  outline: isDark ? null : const Color(0x1A0C2B2D),
                ),
                // The light the glass catches: a sheen over its upper half and
                // a faint glow where its lower edge bends the page beneath.
                // Painted under the items, so icons stay crisp on top.
                painter: _SheenPainter(
                  radius: sizing.radiusPill,
                  isDark: isDark,
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: radius,
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: isDark
                          ? const [Color(0x7A2A3436), Color(0x66161D1F)]
                          // See-through enough that the page moves behind it,
                          // frosted enough that a label over a busy card still
                          // reads; a cool hint so it is not a card's white.
                          : const [Color(0xB3FFFFFF), Color(0x99EEF5F5)],
                    ),
                  ),
                  child: Padding(
                    padding: EdgeInsets.all(sizing.spacingXs),
                    // Widths are computed rather than flexed: the selected item
                    // needs twice the room of the others, and an explicit share
                    // gives both the items and the lens a number to animate.
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        // The selected item counts double, so the shares
                        // always add up to exactly one whatever the tab count.
                        final unit =
                            constraints.maxWidth / (entries.length + 1);
                        final height = _itemHeight(sizing);

                        return SizedBox(
                          height: height,
                          child: Stack(
                            children: [
                              if (selectedIndex >= 0)
                                AnimatedPositionedDirectional(
                                  duration: lensDuration,
                                  curve: lensCurve,
                                  start: unit * selectedIndex,
                                  top: 0,
                                  bottom: 0,
                                  width: unit * 2,
                                  child: _Lens(
                                    radius: sizing.radiusPill,
                                    isDark: isDark,
                                  ),
                                ),
                              Row(
                                children: [
                                  for (final entry in entries)
                                    _NavItem(
                                      destination: entry.value,
                                      isSelected: entry.key == current,
                                      width: entry.key == current
                                          ? unit * 2
                                          : unit,
                                      height: height,
                                      onTap: () => onSelected(entry.key),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// A 1.7× saturation matrix (Rec. 709 luma weights).
  static const List<double> _saturate = [
    1.5512, -0.5006, -0.0505, 0, 0, //
    -0.1488, 1.1994, -0.0505, 0, 0, //
    -0.1488, -0.5006, 1.6495, 0, 0, //
    0, 0, 0, 1, 0, //
  ];
}

/// Lays the page out *under* a floating [AppBottomNavBar], the way
/// `Scaffold.extendBody` does: the body fills the whole height, and its bottom
/// [MediaQuery] padding is raised by the bar's height so a list can add that
/// padding and scroll its last row clear of the glass.
class AppNavBarHost extends StatelessWidget {
  const AppNavBarHost({super.key, required this.body, required this.bar});

  final Widget body;
  final Widget bar;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final inset = AppBottomNavBar.heightOf(context.sizing);

    return Stack(
      children: [
        Positioned.fill(
          child: MediaQuery(
            data: media.copyWith(
              padding: media.padding.copyWith(
                bottom: media.padding.bottom + inset,
              ),
            ),
            child: body,
          ),
        ),
        Positioned(left: 0, right: 0, bottom: 0, child: bar),
      ],
    );
  }
}

/// The selected tab's glass lens: a brighter, brand-tinted droplet sitting in
/// the pane, with its own rim.
class _Lens extends StatelessWidget {
  const _Lens({required this.radius, required this.isDark});

  final double radius;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final primary = AppColors.primary;

    return CustomPaint(
      foregroundPainter: _RimPainter(
        radius: radius,
        isDark: isDark,
        strength: isDark ? 1.1 : 1,
        outline: isDark ? null : primary.withValues(alpha: 0.20),
      ),
      // A droplet: its own highlight across the top, brighter than the pane's.
      painter: _SheenPainter(radius: radius, isDark: isDark, strength: 1.4),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            // No drop shadow: inside the pane it rings the lens with a dark
            // band instead of lifting it. The rim does that job.
            colors: isDark
                ? [
                    Color.lerp(const Color(0x33FFFFFF), primary, 0.28)!,
                    primary.withValues(alpha: 0.30),
                  ]
                // One clean tint rather than white fading into teal, which
                // read as a smudge on a light ground.
                : [
                    primary.withValues(alpha: 0.12),
                    primary.withValues(alpha: 0.20),
                  ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.destination,
    required this.isSelected,
    required this.width,
    required this.height,
    required this.onTap,
  });

  final AppNavDestination destination;
  final bool isSelected;

  /// This item's share of the bar, worked out by [AppBottomNavBar]. Animated
  /// between, so the label opens as the lens arrives.
  final double width;
  final double height;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    final selectedColor = AppColors.isDark
        ? AppColors.primarySoft
        : AppColors.primaryDeep;
    final restColor = AppColors.textPrimary.withValues(alpha: 0.62);

    return Semantics(
      button: true,
      selected: isSelected,
      label: tr(destination.label),
      // The icon and the label are one control, and the label is only drawn on
      // the selected tab — so without this a screen reader announced the
      // destination twice on the tab you were already on and once elsewhere.
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: AppBottomNavBar.duration,
        curve: AppBottomNavBar.curve,
        width: width,
        height: height,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            // A tap that only slides a lens can feel unregistered on a slow
            // frame; the tick confirms it landed.
            HapticFeedback.selectionClick();
            onTap();
          },
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedScale(
                duration: AppBottomNavBar.lensDuration,
                curve: AppBottomNavBar.lensCurve,
                scale: isSelected ? 1.08 : 1,
                child: Icon(
                  isSelected ? destination.activeIcon : destination.icon,
                  size: sizing.iconMd,
                  color: isSelected ? selectedColor : restColor,
                ),
              ),
              // Revealed by a width factor rather than added and removed, so
              // the label slides out from behind the icon instead of appearing
              // on top of it. Flexible because the item's width is decided by
              // the bar, not by how long this word happens to be.
              Flexible(
                child: ClipRect(
                  child: AnimatedAlign(
                    duration: AppBottomNavBar.duration,
                    curve: AppBottomNavBar.curve,
                    alignment: AlignmentDirectional.centerStart,
                    widthFactor: isSelected ? 1 : 0,
                    child: AnimatedOpacity(
                      duration: AppBottomNavBar.duration,
                      curve: AppBottomNavBar.curve,
                      opacity: isSelected ? 1 : 0,
                      child: Padding(
                        padding: EdgeInsetsDirectional.only(
                          start: sizing.spacingXs,
                        ),
                        child: Text(
                          tr(destination.label),
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.fade,
                          style: sizing.text.navLabel.copyWith(
                            color: selectedColor,
                            fontWeight: FontWeight.w700,
                            fontSize: sizing.sp(12),
                          ),
                        ),
                      ),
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

/// The glass edge: a hairline that is bright along the top, where light
/// catches it, and fades towards the bottom.
class _RimPainter extends CustomPainter {
  const _RimPainter({
    required this.radius,
    required this.isDark,
    this.strength = 1,
    this.outline,
  });

  final double radius;
  final bool isDark;
  final double strength;

  /// A hairline drawn just outside the bright rim, for an edge on a light
  /// ground. Null for none.
  final Color? outline;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;

    if (outline case final outline?) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect.deflate(0.5), Radius.circular(radius)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = outline,
      );
    }

    final rrect = RRect.fromRectAndRadius(
      rect.deflate(outline == null ? 0.5 : 1.5),
      Radius.circular(radius),
    );

    final top = isDark ? 0.34 : 0.95;
    final bottom = isDark ? 0.06 : 0.30;

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.white.withValues(alpha: top * strength),
          Colors.white.withValues(alpha: bottom * strength),
        ],
      ).createShader(rect);

    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(_RimPainter old) =>
      old.radius != radius ||
      old.isDark != isDark ||
      old.strength != strength ||
      old.outline != outline;
}

/// Light on the glass: a sheen that fades down from the top edge over the
/// upper part, and a faint glow along the bottom edge — the band where a real
/// pane bends what is behind it. Clipped to the pill.
class _SheenPainter extends CustomPainter {
  const _SheenPainter({
    required this.radius,
    required this.isDark,
    this.strength = 1,
  });

  final double radius;
  final bool isDark;
  final double strength;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));
    final top = (isDark ? 0.10 : 0.55) * strength;
    final bottom = (isDark ? 0.05 : 0.30) * strength;

    canvas.save();
    canvas.clipRRect(rrect);

    // The sheen: an inset band, so it reads as a reflection on a curved
    // surface rather than a flat wash.
    final sheen = Rect.fromLTWH(
      size.height * 0.18,
      1.5,
      size.width - size.height * 0.36,
      size.height * 0.48,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(sheen, Radius.circular(size.height * 0.24)),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: top.clamp(0.0, 1.0)),
            Colors.white.withValues(alpha: 0),
          ],
        ).createShader(sheen),
    );

    // The caustic along the bottom edge.
    final glow = Rect.fromLTWH(
      0,
      size.height * 0.7,
      size.width,
      size.height * 0.3,
    );
    canvas.drawRect(
      glow,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: 0),
            Colors.white.withValues(alpha: bottom.clamp(0.0, 1.0)),
          ],
        ).createShader(glow),
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(_SheenPainter old) =>
      old.radius != radius || old.isDark != isDark || old.strength != strength;
}

/// A soft drop shadow drawn only outside the pill.
class _OuterShadowPainter extends CustomPainter {
  const _OuterShadowPainter({required this.radius, required this.isDark});

  final double radius;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );

    canvas.save();
    canvas.clipPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect((Offset.zero & size).inflate(60))
        ..addRRect(rrect),
    );
    // Dark mode as it was. Light mode lifts further: on a pale page the
    // shadow is most of what separates the bar from what is under it.
    canvas.drawRRect(
      rrect.shift(Offset(0, isDark ? 10 : 12)),
      Paint()
        ..color = isDark ? const Color(0x260C2B2D) : const Color(0x380C2B2D)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, isDark ? 16 : 20),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_OuterShadowPainter old) =>
      old.radius != radius || old.isDark != isDark;
}
