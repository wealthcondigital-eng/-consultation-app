import 'package:flutter/material.dart';

import '../../../../core/responsive/app_sizing.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/remote_avatar.dart';
import '../../../../core/widgets/status_bar_area.dart';
import '../../../../core/l10n/tr.dart';
import 'waving_hand.dart';

/// The shared ground of both home headers: the brand teal lit by three soft
/// glows — mint, sky and a little violet — over a faint dot texture, and cut
/// off at the bottom by a wave rather than a straight edge.
///
/// The glows are why it is called an aurora. A flat gradient slab said "app
/// header"; light moving across a dark sky says something about the brand
/// without needing a word.
class AuroraBackdrop extends StatelessWidget {
  const AuroraBackdrop({super.key, required this.child, this.waveDepth});

  final Widget child;

  /// How far the wave dips. Defaults to a size that suits a phone.
  final double? waveDepth;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    final depth = waveDepth ?? sizing.r(34);

    // The night-sky version in both themes, by choice: the deeper teal is what
    // makes the glows read as light. The page under it still follows the
    // theme.

    // Tells the status bar while it is under the solid part of the header,
    // so the bar can turn canvas-coloured once it has scrolled away.
    return StatusBarArea.trackHeader(
      overlap: depth,
      child: ClipPath(
        clipper: _WaveClipper(depth: depth),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                AppPalette.dark.gradientStart,
                AppPalette.dark.gradientEnd,
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Stack(
            children: [
              // The glows. Positioned past the edges so only their soft
              // falloff shows, never a circle's rim.
              _Glow(
                right: -sizing.r(90),
                top: -sizing.r(110),
                size: sizing.r(300),
                color: const Color(0xFF5EE6C8),
                opacity: 0.30,
              ),
              _Glow(
                left: -sizing.r(120),
                bottom: -sizing.r(140),
                size: sizing.r(320),
                color: const Color(0xFF38BDF8),
                opacity: 0.20,
              ),
              _Glow(
                left: sizing.r(120),
                top: -sizing.r(60),
                size: sizing.r(200),
                color: const Color(0xFF9B8CFF),
                opacity: 0.16,
              ),
              const Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(painter: _DotsPainter()),
                ),
              ),
              Padding(
                // Room for the wave, so nothing is cut by it. On a page that runs
                // up behind the status bar the aurora reaches the top of the
                // display and its content starts under the bar; elsewhere a
                // SafeArea has already taken the inset and this is zero.
                padding: EdgeInsets.only(
                  top: MediaQuery.paddingOf(context).top,
                  bottom: depth,
                ),
                child: child,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({
    this.left,
    this.right,
    this.top,
    this.bottom,
    required this.size,
    required this.color,
    required this.opacity,
  });

  final double? left;
  final double? right;
  final double? top;
  final double? bottom;
  final double size;
  final Color color;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: left,
      right: right,
      top: top,
      bottom: bottom,
      child: IgnorePointer(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [
                color.withValues(alpha: opacity),
                color.withValues(alpha: 0),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A fine grid of dots that fades out towards the bottom.
class _DotsPainter extends CustomPainter {
  const _DotsPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const gap = 18.0;
    final paint = Paint();

    for (var y = gap / 2; y < size.height; y += gap) {
      final fade = (1 - y / size.height).clamp(0.0, 1.0);
      paint.color = Colors.white.withValues(alpha: 0.09 * fade);
      for (var x = gap / 2; x < size.width; x += gap) {
        canvas.drawCircle(Offset(x, y), 1, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DotsPainter old) => false;
}

/// The bottom edge: low on the left, rising to the right, in one long curve.
class _WaveClipper extends CustomClipper<Path> {
  const _WaveClipper({required this.depth});

  final double depth;

  @override
  Path getClip(Size size) {
    final w = size.width;
    final h = size.height;

    return Path()
      ..lineTo(0, h)
      ..cubicTo(w * 0.30, h, w * 0.50, h - depth * 1.1, w * 0.78, h - depth)
      ..quadraticBezierTo(w * 0.92, h - depth * 0.95, w, h - depth * 0.55)
      ..lineTo(w, 0)
      ..close();
  }

  @override
  bool shouldReclip(_WaveClipper old) => old.depth != depth;
}

/// Who is signed in: a ringed photo with the greeting and name beside it,
/// set straight on the aurora with no container around them. The whole group
/// is the way into the profile.
class IdentityCapsule extends StatelessWidget {
  const IdentityCapsule({
    super.key,
    required this.greeting,
    required this.name,
    required this.onTap,
    this.photoPath,
    this.initials,
    this.isOnline,
  });

  final String greeting;
  final String name;
  final VoidCallback onTap;
  final String? photoPath;

  /// Null draws a person glyph in place of letters.
  final String? initials;

  /// Non-null draws a presence dot on the photo: the doctor's header.
  final bool? isOnline;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    final avatar = sizing.r(46);
    final ring = sizing.r(2.5);
    final radius = BorderRadius.circular(sizing.radiusLg);

    return Semantics(
      button: true,
      label: tr('Your profile'),
      // The photo labels itself with the name, which would be announced where
      // the destination belongs.
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Padding(
            padding: EdgeInsetsDirectional.fromSTEB(
              0,
              sizing.r(4),
              sizing.spacingSm,
              sizing.r(4),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // A soft white ring lifts the photo off the dark teal.
                    Container(
                      padding: EdgeInsets.all(ring),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.35),
                      ),
                      child: switch (initials) {
                        final initials? when initials != '?' => RemoteAvatar(
                          path: photoPath,
                          initials: initials,
                          size: avatar,
                        ),
                        _ => Container(
                          width: avatar,
                          height: avatar,
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.person_rounded,
                            size: sizing.iconMd,
                            color: AppColors.primary,
                          ),
                        ),
                      },
                    ),
                    if (isOnline case final online?)
                      Positioned(
                        right: -sizing.r(1),
                        bottom: -sizing.r(1),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          width: sizing.r(13),
                          height: sizing.r(13),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: online
                                ? AppColors.successStrong
                                : AppColors.textTertiary,
                            border: Border.all(
                              color: Colors.white,
                              width: sizing.r(2),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                SizedBox(width: sizing.spacingSm + sizing.r(2)),
                Flexible(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text.rich(
                        TextSpan(
                          text: '$greeting ',
                          children: [
                            WidgetSpan(
                              alignment: PlaceholderAlignment.middle,
                              child: WavingHand(style: sizing.text.metaLabel),
                            ),
                          ],
                        ),
                        style: sizing.text.metaLabel.copyWith(
                          color: AppColors.onBrandMuted,
                          fontWeight: FontWeight.w600,
                          fontSize: sizing.sp(13),
                        ),
                        maxLines: 1,
                        semanticsLabel: greeting,
                      ),
                      Text(
                        name,
                        style: sizing.text.cardTitle.copyWith(
                          color: AppColors.onBrand,
                          fontWeight: FontWeight.w800,
                          fontSize: sizing.sp(20),
                          height: 1.2,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A small frosted chip on the aurora: `☾ Sat, 5 Dec`, `Cardiologist`.
class AuroraChip extends StatelessWidget {
  const AuroraChip({super.key, required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: sizing.spacingSm,
        vertical: sizing.r(5),
      ),
      decoration: BoxDecoration(
        color: AppColors.onBrandSurface,
        borderRadius: BorderRadius.circular(sizing.radiusPill),
        border: Border.all(color: AppColors.onBrandBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: sizing.iconXs * 0.85, color: AppColors.onBrand),
          SizedBox(width: sizing.spacingXxs + 1),
          Flexible(
            child: Text(
              label,
              style: sizing.text.metaLabel.copyWith(
                color: AppColors.onBrand,
                fontWeight: FontWeight.w700,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

/// Today's date as a quiet line on the aurora — `THU, 24 DEC` — rather than a
/// chip: it is context, not something to tap, so it should not look like one.
class AuroraDateLine extends StatelessWidget {
  const AuroraDateLine({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;

    return Text(
      label.toUpperCase(),
      style: sizing.text.metaLabel.copyWith(
        color: AppColors.onBrand.withValues(alpha: 0.72),
        fontWeight: FontWeight.w700,
        letterSpacing: 1.2,
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}
