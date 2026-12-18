import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/branding/app_brand.dart';
import '../../../../app/router/app_routes.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/logging/auth_logger.dart';
import '../../../../core/responsive/app_sizing.dart';
import '../../../../core/session/session_expiry.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_snackbar.dart';
import '../../../auth/domain/usecases/sign_out.dart';
import '../../../../core/widgets/app_logo.dart';
import '../../domain/entities/start_destination.dart';
import '../../domain/usecases/resolve_start_destination.dart';
import '../../../../core/l10n/tr.dart';

/// The screen every launch opens on: the brand on the gradient while the app
/// decides where the user belongs.
///
/// It decides first and looks like something second, but both matter. A
/// restored session is resolved in milliseconds, and a launch that flickers
/// through a blank frame into a dashboard reads as a glitch rather than as an
/// app starting — so the brand is held for [_minimumDwell] however fast the
/// answer arrives. The gradient and the lockup are the same ones the landing
/// screen opens with, which is what lets the splash hand over to it instead of
/// cutting to it.
///
/// This holds no state beyond "still deciding", so it calls the use case
/// directly rather than carrying a controller for one boolean.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  /// How long the brand stays up, even when the decision is instant.
  ///
  /// Long enough to read the wordmark, short enough that a returning user does
  /// not feel held: the intro settles at 700ms, and this leaves it a moment at
  /// rest before the screen changes.
  static const Duration _minimumDwell = Duration(milliseconds: 1200);

  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  )..forward();

  late final Animation<double> _fade = CurvedAnimation(
    parent: _intro,
    curve: Curves.easeOut,
  );

  /// Rises to its full size rather than falling to it: the mark should read as
  /// arriving, and anything that starts oversized reads as a dismissal.
  late final Animation<double> _scale = Tween<double>(
    begin: 0.92,
    end: 1,
  ).animate(CurvedAnimation(parent: _intro, curve: Curves.easeOutCubic));

  /// The heartbeat behind the badge: rings that leave it and fade, on a loop
  /// for as long as the splash is up. Started after the first frame so the
  /// intro, not the loop, is what the eye catches first.
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );

  Timer? _slowLaunch;

  /// The remainder of the dwell, and the future [_resolve] is waiting on for it.
  Timer? _dwell;
  Completer<void>? _dwellDone;

  /// Whether the decision has outlasted the dwell — a cold network, a server
  /// taking its time. Only then is there anything to report: a spinner shown
  /// for 200ms is noise, and one shown for four seconds is the difference
  /// between waiting and being stuck.
  bool _isSlow = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Still where reduced motion is asked for: the rings are decoration.
      if (mounted && !MediaQuery.disableAnimationsOf(context)) {
        _pulse.repeat();
      }
    });
    _slowLaunch = Timer(_minimumDwell, () {
      if (mounted) setState(() => _isSlow = true);
    });
    _resolve();
  }

  @override
  void dispose() {
    _slowLaunch?.cancel();
    _releaseDwell();
    _intro.dispose();
    _pulse.dispose();
    super.dispose();
  }

  /// Holds the brand on screen for the rest of [_minimumDwell], if any is left.
  ///
  /// A plain `Future.delayed` cannot be called off, and a splash that is torn
  /// down mid-hold would leave the timer running against a disposed tree.
  Future<void> _holdForBrand(Stopwatch since) {
    _slowLaunch?.cancel();

    final remaining = _minimumDwell - since.elapsed;
    if (remaining <= Duration.zero) return Future<void>.value();

    final held = _dwellDone = Completer<void>();
    _dwell = Timer(remaining, _releaseDwell);
    return held.future;
  }

  /// Lets [_resolve] go on — because the hold is over, or because the screen is
  /// going away and there is no brand left to hold. The `mounted` check on the
  /// far side of the await tells the two apart.
  void _releaseDwell() {
    _dwell?.cancel();
    _dwell = null;

    final held = _dwellDone;
    _dwellDone = null;
    if (held != null && !held.isCompleted) held.complete();
  }

  Future<void> _resolve() async {
    final elapsed = Stopwatch()..start();
    final entry = await sl<ResolveStartDestination>()();

    AuthLogger.event('STARTUP · resolved entry point', {
      'destination': entry.destination.name,
      'doctor application': entry.application?.status.name ?? '(none)',
    });

    await _holdForBrand(elapsed);

    // The awaits crossed async gaps; the widget may be gone — including
    // because the app-wide session gate saw the same 401 and has already moved
    // the app to the landing screen, which is a complete outcome, not a race to
    // recover from.
    if (!mounted) return;

    // The two outcomes that end the session and return to the role choice.
    //
    //  * registrationAbandoned — a registration form left half-done, with no
    //    usable profile on the other side to fall back to.
    //  * sessionExpired — the server refused the token outright. The account
    //    behind it is gone, and no local check could have caught that: the
    //    token is unexpired and well-formed, which is exactly why this used to
    //    end with a doctor staring at a certificate upload form.
    //
    // Ended here rather than carried into either app, so the next launch asks
    // the question again from a clean start.
    final endsSession =
        entry.destination == StartDestination.sessionExpired ||
        entry.destination == StartDestination.registrationAbandoned;

    if (endsSession) {
      await sl<SignOut>()().catchError((Object _) {});
      if (!mounted) return;

      // An unfinished registration is this screen's own finding, so it always
      // speaks. An expired session is a 401 the
      // app-wide gate can have seen first, so that message is claimed rather
      // than said twice.
      final shouldExplain =
          entry.destination != StartDestination.sessionExpired ||
          sl<SessionExpiry>().claim();

      if (shouldExplain) {
        final message = entry.notice ?? 'Please sign in again to continue.';

        // An unfinished registration is not a fault and nothing was lost that
        // the user had not already abandoned — so it is told as a fact, not
        // coloured as an error.
        if (entry.destination == StartDestination.registrationAbandoned) {
          AppSnackBar.info(context, message);
        } else {
          AppSnackBar.error(context, message);
        }
      }

      Navigator.of(context).pushReplacementNamed(AppRoutes.landing);
      return;
    }

    // A landing that carries a notice is [StartEntry.unconfirmed]: the lookups
    // could not answer and the session was deliberately kept, so this says what
    // happened without signing anybody out. Shown as a warning rather than an
    // error — nothing is broken on the user's side and the fix is to try again.
    if (entry.destination == StartDestination.landing && entry.notice != null) {
      AppSnackBar.warning(context, entry.notice!);
    }

    // Replaces rather than pushes: there is nothing to go back to, and a back
    // gesture must not return anyone to a blank splash.
    Navigator.of(context).pushReplacementNamed(
      switch (entry.destination) {
        StartDestination.landing ||
        // Unreachable — both handled above — but the switch must stay
        // exhaustive so adding a destination is a compile error rather than a
        // silent fall-through to the wrong app.
        StartDestination.sessionExpired ||
        StartDestination.registrationAbandoned => AppRoutes.landing,
        StartDestination.completeProfile => AppRoutes.completeProfile,
        StartDestination.home => AppRoutes.home,
        StartDestination.adminQueue => AppRoutes.adminQueue,
        StartDestination.doctorSetup => AppRoutes.doctorProfileSetup,
        StartDestination.doctorPending => AppRoutes.doctorApplicationPending,
        StartDestination.doctorApproved => AppRoutes.doctorApplicationApproved,
        StartDestination.doctorHome => AppRoutes.doctorHome,
      },
      // Only the pending screen reads it; the others ignore an extra argument.
      arguments: entry.application,
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    // Room for the maker line and, on a slow launch, the spinner above it —
    // matched at the top so the lockup stays on the optical centre.
    final footer = sizing.spacingXxxl + sizing.iconSm + sizing.spacingXs;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      // Light icons at both ends: the gradient is the whole screen here, with
      // no white sheet at the bottom to hold the navigation bar.
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: _SplashBackdrop.bottom,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: AppColors.primary,
        body: _SplashBackdrop(
          child: SafeArea(
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: sizing.screenPaddingH,
                vertical: sizing.screenPaddingV,
              ),
              child: Column(
                children: [
                  // Balances the footer below, so the lockup sits on the
                  // optical centre rather than being nudged up by it.
                  SizedBox(height: footer),
                  Expanded(
                    child: Center(
                      child: FadeTransition(
                        opacity: _fade,
                        child: ScaleTransition(
                          scale: _scale,
                          child: _SplashLockup(pulse: _pulse),
                        ),
                      ),
                    ),
                  ),
                  // The maker line always; the spinner above it only once a
                  // launch has outrun the dwell.
                  SizedBox(
                    height: footer,
                    child: FadeTransition(
                      opacity: _fade,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          if (_isSlow) ...[
                            const _SlowLaunchHint(),
                            SizedBox(height: sizing.spacingXs),
                          ],
                          const _MakerLine(),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A deep teal, lighter at the top, with two soft glows — the light the
/// home screen's aurora header is built from, so launch and home read as one
/// surface.
class _SplashBackdrop extends StatelessWidget {
  const _SplashBackdrop({required this.child});

  final Widget child;

  static const Color top = Color(0xFF1F8C91);
  static const Color bottom = Color(0xFF0E4A4E);

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [top, Color(0xFF176A6F), bottom],
          stops: [0, 0.55, 1],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          const _Glow(
            alignment: Alignment(-1.1, -0.85),
            color: Color(0x5532D3C9),
          ),
          const _Glow(
            alignment: Alignment(1.2, 0.35),
            color: Color(0x3348B6FF),
          ),
          child,
        ],
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.alignment, required this.color});

  final Alignment alignment;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context).shortestSide * 1.1;

    return IgnorePointer(
      child: Align(
        alignment: alignment,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(colors: [color, color.withAlpha(0)]),
          ),
        ),
      ),
    );
  }
}

/// Badge, wordmark and tagline, at the size a launch screen can afford.
class _SplashLockup extends StatelessWidget {
  const _SplashLockup({required this.pulse});

  final Animation<double> pulse;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    final text = sizing.text;
    final badge = sizing.r(120);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox.square(
          // Room for the rings to travel before they fade.
          dimension: badge * 1.9,
          child: Stack(
            alignment: Alignment.center,
            children: [
              _PulseRings(animation: pulse, diameter: badge),
              Container(
                width: badge,
                height: badge,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF062F32).withValues(alpha: 0.35),
                      blurRadius: sizing.r(28),
                      offset: Offset(0, sizing.r(12)),
                    ),
                  ],
                ),
                // The mark in brand teal on white: the heart reads as the
                // product, and the pulse cut through it shows the white disc.
                child: AppLogoMark(
                  size: badge * 0.56,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: sizing.spacingMd),
        Text(
          AppBrand.name,
          style: text.brandTitle.copyWith(
            color: AppColors.onBrand,
            letterSpacing: -0.5,
          ),
        ),
        SizedBox(height: sizing.spacingXs),
        Text(
          tr(AppBrand.tagline),
          style: text.brandTagline.copyWith(color: AppColors.onBrandMuted),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

/// Two rings leaving the badge half a beat apart, growing and fading — a
/// heartbeat you can see, without a single element that moves on its own.
class _PulseRings extends StatelessWidget {
  const _PulseRings({required this.animation, required this.diameter});

  final Animation<double> animation;
  final double diameter;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: animation,
        builder: (context, _) => CustomPaint(
          size: Size.square(diameter * 1.9),
          painter: _RingsPainter(progress: animation.value, diameter: diameter),
        ),
      ),
    );
  }
}

class _RingsPainter extends CustomPainter {
  const _RingsPainter({required this.progress, required this.diameter});

  final double progress;
  final double diameter;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final maxGrowth = (size.shortestSide - diameter) / 2;

    // A soft halo that is always there, so the badge has a ring around it
    // even on the frame before the loop starts and with motion turned off.
    canvas.drawCircle(
      centre,
      diameter / 2 + maxGrowth * 0.18,
      Paint()..color = Colors.white.withValues(alpha: 0.10),
    );

    for (final offset in [0.0, 0.5]) {
      final t = (progress + offset) % 1.0;
      final eased = Curves.easeOutCubic.transform(t);
      canvas.drawCircle(
        centre,
        diameter / 2 + maxGrowth * eased,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = Colors.white.withValues(alpha: 0.45 * (1 - t)),
      );
    }
  }

  @override
  bool shouldRepaint(_RingsPainter old) => old.progress != progress;
}

/// Who makes the app, quietly, where the progress hint would otherwise be.
class _MakerLine extends StatelessWidget {
  const _MakerLine();

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;

    return Center(
      child: Text(
        tr('by Neslife Research'),
        style: sizing.text.metaLabel.copyWith(
          color: AppColors.onBrandMuted,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}

/// Shown only once a launch has outrun the dwell, so the screen says it is
/// still working rather than looking frozen.
class _SlowLaunchHint extends StatelessWidget {
  const _SlowLaunchHint();

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;

    return Center(
      child: SizedBox.square(
        dimension: sizing.iconSm,
        child: const CircularProgressIndicator(
          strokeWidth: 2,
          color: AppColors.onBrandMuted,
        ),
      ),
    );
  }
}
