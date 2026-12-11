import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// The app's mark: a heart with a heartbeat line cut through it.
///
/// The heart says care, the pulse says a live connection to a doctor — the
/// consultation happening now rather than a hospital sign. The source artwork
/// is `assets/branding/app_logo_mark.svg`; this painter draws the same shapes
/// on the same 100 × 90 grid.
///
/// The pulse is a **hole**, not a second colour. One fill means the mark works
/// on the brand gradient, on white, in a notification tray and as Android's
/// single-colour themed icon without a variant for each.
///
/// Drawn rather than shipped as a bitmap, so it stays crisp at every size the
/// responsive scale produces and can be recoloured by the caller.
class AppLogoMark extends StatelessWidget {
  const AppLogoMark({super.key, required this.size, this.color});

  /// The width of the mark. Height follows the aspect ratio below.
  final double size;

  /// What the heart is filled with. The pulse shows whatever is behind.
  final Color? color;

  /// A little wider than tall, like the heart.
  static const double aspectRatio = 100 / 90;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size / aspectRatio,
      child: CustomPaint(
        painter: _LogoPainter(color: color ?? AppColors.primary),
      ),
    );
  }
}

class _LogoPainter extends CustomPainter {
  const _LogoPainter({required this.color});

  final Color color;

  /// The mark is designed on a 100 × 90 grid and scaled from there, so every
  /// proportion below is a fixed relationship rather than a number that has to
  /// be re-tuned per size.
  static const Size _grid = Size(100, 90);

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / _grid.width;
    canvas.save();
    canvas.scale(scale);

    // A layer of its own, so clearing the pulse punches through the heart
    // only and not whatever the mark is drawn over.
    canvas.saveLayer(Offset.zero & _grid, Paint());
    canvas.drawPath(
      _heart(),
      Paint()
        ..color = color
        ..isAntiAlias = true,
    );
    canvas.drawPath(
      _pulse(),
      Paint()
        ..blendMode = BlendMode.clear
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..isAntiAlias = true,
    );
    canvas.restore();

    canvas.restore();
  }

  static Path _heart() => Path()
    ..moveTo(50, 86)
    ..cubicTo(20, 65, 4, 49, 4, 29)
    ..cubicTo(4, 14, 15, 4, 29, 4)
    ..cubicTo(38, 4, 46, 9, 50, 16)
    ..cubicTo(54, 9, 62, 4, 71, 4)
    ..cubicTo(85, 4, 96, 14, 96, 29)
    ..cubicTo(96, 49, 80, 65, 50, 86)
    ..close();

  /// Flat, a small rise, a dip, the tall spike, then flat again — read left
  /// to right as a beat. Runs past the heart's edges so it cuts clean through.
  static Path _pulse() => Path()
    ..moveTo(2, 46)
    ..lineTo(30, 46)
    ..lineTo(37, 34)
    ..lineTo(46, 62)
    ..lineTo(56, 20)
    ..lineTo(63, 46)
    ..lineTo(98, 46);

  @override
  bool shouldRepaint(_LogoPainter oldDelegate) => oldDelegate.color != color;
}

/// The mark on its brand tile — the app icon, and the lockup on the launch
/// screens.
///
/// A squircle rather than a circle: it is the shape the icon is masked to on
/// both platforms, so the badge in the app and the icon on the home screen are
/// recognisably the same object.
class AppLogoTile extends StatelessWidget {
  const AppLogoTile({super.key, required this.size, this.radiusFactor = 0.24});

  final double size;

  /// Corner radius as a fraction of [size]. The default matches the mask iOS
  /// applies and Android's adaptive shape.
  final double radiusFactor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: AppColors.brandSweep,
        borderRadius: BorderRadius.circular(size * radiusFactor),
      ),
      // The mark sits in the middle ~58%, which keeps it clear of the corner
      // mask on a circular launcher and of a notification tray's crop.
      child: AppLogoMark(size: size * 0.58, color: AppColors.onBrand),
    );
  }
}
