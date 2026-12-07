import 'dart:async';

import 'package:flutter/material.dart';

import '../di/service_locator.dart';
import '../l10n/tr.dart';
import '../responsive/app_sizing.dart';
import '../theme/app_colors.dart';
import '../widgets/app_logo.dart';
import 'app_update_controller.dart';

/// Asks Play for an update and, if there is one the user may put off, raises
/// [AppUpdateSheet]. Draws nothing itself; sits on both home screens.
///
/// A required (immediate) update is not this widget's: [AppUpdateGate] covers
/// the whole app for it instead.
///
/// Asks on launch, again on coming back to the app once the last answer is
/// an hour old, and at once when a "new version" notification arrives or is
/// tapped — so a release reaches people who never close the app, too.
class AppUpdatePrompter extends StatefulWidget {
  const AppUpdatePrompter({super.key});

  @override
  State<AppUpdatePrompter> createState() => _AppUpdatePrompterState();
}

class _AppUpdatePrompterState extends State<AppUpdatePrompter>
    with WidgetsBindingObserver {
  late final AppUpdateController _controller = sl<AppUpdateController>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller
      ..addListener(_onChanged)
      ..check();
    // An update found before this screen existed (a second home screen, a
    // return from elsewhere) still gets its one sheet.
    WidgetsBinding.instance.addPostFrameCallback((_) => _onChanged());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.removeListener(_onChanged);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _controller.recheck();
  }

  void _onChanged() {
    if (!mounted) return;

    if (_controller.phase == AppUpdatePhase.available &&
        !_controller.isRequired &&
        !_controller.isDismissed &&
        _controller.claimPrompt()) {
      // After the frame: a sheet cannot be pushed mid-build. And ask for that
      // frame — the update check finishes in the background, and a screen
      // nobody is touching would otherwise not draw one, leaving the sheet
      // queued until the next scroll or tap.
      WidgetsBinding.instance
        ..addPostFrameCallback((_) {
          if (mounted) AppUpdateSheet.show(context);
        })
        ..ensureVisualUpdate();
    }
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

/// Holds the whole app behind [AppUpdateRequiredScreen] while an immediate
/// update is waiting: nothing underneath can be seen or tapped until it is
/// installed, and Play restarts the app into the new version.
///
/// Sits above the navigator, so it covers sign-in as much as the dashboards,
/// and asks Play itself on launch and on coming back to the app. Never while
/// a call is under way: [deferWhile] holds it off until the call ends.
class AppUpdateGate extends StatefulWidget {
  const AppUpdateGate({
    super.key,
    required this.child,
    this.deferWhile,
    this.deferChanges,
  });

  final Widget child;

  /// True while the gate must wait — a call in progress.
  final bool Function()? deferWhile;

  /// Notifies when [deferWhile]'s answer may have changed.
  final Listenable? deferChanges;

  @override
  State<AppUpdateGate> createState() => _AppUpdateGateState();
}

class _AppUpdateGateState extends State<AppUpdateGate>
    with WidgetsBindingObserver {
  AppUpdateController? _controller;

  @override
  void initState() {
    super.initState();
    if (sl.isRegistered<AppUpdateController>()) {
      _controller = sl<AppUpdateController>();
      WidgetsBinding.instance.addObserver(this);
      unawaited(_controller!.check());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_controller?.recheck());
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller == null) return widget.child;

    final defer = widget.deferWhile;
    return ListenableBuilder(
      listenable: Listenable.merge([controller, ?widget.deferChanges]),
      builder: (context, child) {
        final blocked =
            controller.isRequired &&
            controller.phase != AppUpdatePhase.none &&
            !(defer?.call() ?? false);

        return Stack(
          children: [
            // Kept alive underneath, so the app is just where it was once the
            // update is put in — but unreachable: no taps, no screen reader.
            ExcludeSemantics(
              excluding: blocked,
              child: AbsorbPointer(absorbing: blocked, child: child),
            ),
            if (blocked)
              const Positioned.fill(child: AppUpdateRequiredScreen()),
          ],
        );
      },
      child: widget.child,
    );
  }
}

/// "Update to continue" — the full screen an immediate update puts over the
/// app. There is no Later and no way past it but the update.
class AppUpdateRequiredScreen extends StatelessWidget {
  const AppUpdateRequiredScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    final controller = sl<AppUpdateController>();

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final phase = controller.phase;
        final busy = _isBusy(phase);
        final failed = phase == AppUpdatePhase.failed;

        return Material(
          // The brand's night sky in both themes: this screen is about the
          // app itself, not any one page of it.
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
                _Glow(
                  right: -sizing.r(120),
                  top: -sizing.r(120),
                  size: sizing.r(340),
                  color: const Color(0xFF5EE6C8),
                  opacity: 0.28,
                ),
                _Glow(
                  left: -sizing.r(140),
                  bottom: -sizing.r(80),
                  size: sizing.r(340),
                  color: const Color(0xFF38BDF8),
                  opacity: 0.20,
                ),
                SafeArea(
                  child: LayoutBuilder(
                    builder: (context, constraints) => SingleChildScrollView(
                      padding: EdgeInsets.symmetric(
                        horizontal: sizing.screenPaddingH,
                      ),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: constraints.maxHeight,
                        ),
                        child: IntrinsicHeight(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SizedBox(height: sizing.spacingXl),
                              const Spacer(),
                              Center(
                                child: _AppIcon(
                                  controller: controller,
                                  size: sizing.r(92),
                                  onDark: true,
                                ),
                              ),
                              SizedBox(height: sizing.spacingLg),
                              Center(
                                child: _Tag(
                                  icon: Icons.priority_high_rounded,
                                  label: tr('Update required'),
                                  onDark: true,
                                ),
                              ),
                              SizedBox(height: sizing.spacingSm),
                              Text(
                                busy
                                    ? AppUpdateSheet._title(controller)
                                    : failed
                                    ? tr('Update didn’t finish')
                                    : tr('Update to continue'),
                                textAlign: TextAlign.center,
                                style: sizing.text.headline.copyWith(
                                  color: AppColors.onBrand,
                                  fontSize: sizing.sp(26),
                                  fontWeight: FontWeight.w800,
                                  height: 1.15,
                                ),
                              ),
                              SizedBox(height: sizing.spacingXs),
                              Text(
                                busy
                                    ? tr(
                                        'Keep the app open. It restarts by itself when it’s done.',
                                      )
                                    : failed
                                    ? tr('Check your connection and try again.')
                                    : tr(
                                        'This version is no longer supported. Update to keep consulting with your doctors.',
                                      ),
                                textAlign: TextAlign.center,
                                style: sizing.text.cardSubtitle.copyWith(
                                  color: AppColors.onBrandMuted,
                                  height: 1.45,
                                ),
                              ),
                              SizedBox(height: sizing.spacingMd),
                              Center(
                                child: _VersionJump(
                                  controller: controller,
                                  onDark: true,
                                ),
                              ),
                              SizedBox(height: sizing.spacingLg),
                              _Panel(
                                onDark: true,
                                child: busy
                                    ? _Progress(
                                        controller: controller,
                                        onDark: true,
                                      )
                                    : _WhatsNew(
                                        notes: controller.releaseNotes,
                                        onDark: true,
                                      ),
                              ),
                              const Spacer(),
                              SizedBox(height: sizing.spacingLg),
                              if (!busy)
                                _UpdateButton(
                                  label: failed
                                      ? tr('Try again')
                                      : tr('Update now'),
                                  icon: failed
                                      ? Icons.refresh_rounded
                                      : Icons.system_update_rounded,
                                  onTap: controller.start,
                                  onDark: true,
                                ),
                              SizedBox(height: sizing.spacingSm),
                              _Footnote(onDark: true),
                              SizedBox(height: sizing.spacingMd),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// "Update available" — the offer for an update the user may put off.
///
/// The app's own icon in soft rings, the jump from this version to the new
/// one, what is new, and Update now with Not now under it. Through the
/// download the rings become a ring that fills around the icon, and the list
/// becomes the download's progress. Not now hands the offer to the profile's
/// [AppUpdateCard].
class AppUpdateSheet extends StatelessWidget {
  const AppUpdateSheet({super.key});

  static Future<void> show(BuildContext context) {
    final controller = sl<AppUpdateController>();
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      elevation: 0,
      isScrollControlled: true,
      builder: (_) => const AppUpdateSheet(),
    ).then((_) {
      // Closed without starting: that is a Later too.
      if (controller.phase == AppUpdatePhase.available) controller.dismiss();
    });
  }

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    final controller = sl<AppUpdateController>();

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final phase = controller.phase;
        final busy = _isBusy(phase);
        final failed = phase == AppUpdatePhase.failed;

        // Finished, vanished, or turned required — the gate has it then.
        if (phase == AppUpdatePhase.none || controller.isRequired) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted) Navigator.of(context).maybePop();
          });
        }

        return ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.9,
          ),
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(sizing.r(28)),
              ),
            ),
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  sizing.screenPaddingH,
                  sizing.spacingSm,
                  sizing.screenPaddingH,
                  sizing.spacingMd,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: sizing.r(40),
                        height: sizing.r(4),
                        decoration: BoxDecoration(
                          color: AppColors.border,
                          borderRadius: BorderRadius.circular(
                            sizing.radiusPill,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(height: sizing.spacingLg),
                    Center(
                      child: _AppIcon(
                        controller: controller,
                        size: sizing.r(76),
                      ),
                    ),
                    SizedBox(height: sizing.spacingMd),
                    Text(
                      _title(controller),
                      textAlign: TextAlign.center,
                      style: sizing.text.headline.copyWith(
                        fontSize: sizing.sp(22),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: sizing.spacingXxs),
                    Text(
                      _subtitle(controller),
                      textAlign: TextAlign.center,
                      style: sizing.text.cardSubtitle.copyWith(height: 1.4),
                    ),
                    SizedBox(height: sizing.spacingMd),
                    Center(child: _VersionJump(controller: controller)),
                    SizedBox(height: sizing.spacingLg),
                    _Panel(
                      tone: failed ? AppColors.warning : null,
                      child: busy
                          ? _Progress(controller: controller)
                          : failed
                          ? const _FailedNote()
                          : _WhatsNew(notes: controller.releaseNotes),
                    ),
                    SizedBox(height: sizing.spacingLg),
                    if (!busy) ...[
                      _UpdateButton(
                        label: failed ? tr('Try again') : tr('Update now'),
                        icon: failed
                            ? Icons.refresh_rounded
                            : Icons.system_update_rounded,
                        onTap: controller.start,
                      ),
                      SizedBox(height: sizing.spacingXs),
                      TextButton(
                        onPressed: () {
                          controller.dismiss();
                          Navigator.of(context).pop();
                        },
                        style: TextButton.styleFrom(
                          minimumSize: Size.fromHeight(sizing.r(44)),
                        ),
                        child: Text(
                          tr('Not now'),
                          style: sizing.text.sectionAction.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                    SizedBox(height: sizing.spacingXs),
                    const _Footnote(),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  static String _title(AppUpdateController controller) =>
      switch (controller.phase) {
        AppUpdatePhase.starting => tr('Getting the update ready'),
        AppUpdatePhase.downloading => tr('Updating the app'),
        AppUpdatePhase.installing => tr('Update ready'),
        AppUpdatePhase.failed => tr('Update didn’t finish'),
        _ =>
          controller.isRequired
              ? tr('Important update')
              : tr('A new version is ready'),
      };

  static String _subtitle(AppUpdateController controller) =>
      switch (controller.phase) {
        AppUpdatePhase.starting || AppUpdatePhase.downloading => tr(
          'You can keep using the app. We’ll restart it when it’s done.',
        ),
        AppUpdatePhase.installing => tr('Restarting the app…'),
        AppUpdatePhase.failed => tr('Check your connection and try again.'),
        _ =>
          controller.isRequired
              ? tr('Please update to keep consulting without interruptions.')
              : tr('Update now for the best consultation experience.'),
      };
}

/// The app's icon, with what is happening around it: soft rings while it
/// waits, a ring that fills through the download, and a badge for the phase.
class _AppIcon extends StatelessWidget {
  const _AppIcon({
    required this.controller,
    required this.size,
    this.onDark = false,
  });

  final AppUpdateController controller;
  final double size;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    final phase = controller.phase;
    final busy = _isBusy(phase);
    final failed = phase == AppUpdatePhase.failed;
    final outer = size * 1.62;
    final ring = onDark ? Colors.white : AppColors.primary;

    return SizedBox.square(
      dimension: outer,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (busy)
            SizedBox.square(
              dimension: size * 1.36,
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: controller.progress),
                duration: const Duration(milliseconds: 300),
                builder: (context, value, _) => CircularProgressIndicator(
                  value: phase == AppUpdatePhase.starting ? null : value,
                  strokeWidth: sizing.r(5),
                  strokeCap: StrokeCap.round,
                  backgroundColor: ring.withValues(alpha: 0.14),
                  valueColor: AlwaysStoppedAnimation(
                    onDark ? const Color(0xFF5EE6C8) : AppColors.primary,
                  ),
                ),
              ),
            )
          else ...[
            _Ring(size: outer, color: ring.withValues(alpha: 0.06)),
            _Ring(size: size * 1.32, color: ring.withValues(alpha: 0.10)),
          ],
          DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(size * 0.24),
              boxShadow: [
                BoxShadow(
                  color: (onDark ? Colors.black : AppColors.primary).withValues(
                    alpha: 0.28,
                  ),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            // A thin light rim on the dark sky, where the teal tile would
            // otherwise melt into the teal behind it.
            position: DecorationPosition.background,
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(size * 0.24),
                border: onDark
                    ? Border.all(
                        color: Colors.white.withValues(alpha: 0.28),
                        width: sizing.r(1.5),
                      )
                    : null,
              ),
              child: AppLogoTile(size: size),
            ),
          ),
          Positioned(
            right: (outer - size) / 2 - sizing.r(8),
            bottom: (outer - size) / 2 - sizing.r(8),
            child: Container(
              width: sizing.r(32),
              height: sizing.r(32),
              decoration: BoxDecoration(
                color: failed ? AppColors.warning : AppColors.successStrong,
                shape: BoxShape.circle,
                border: Border.all(
                  color: onDark
                      ? AppPalette.dark.gradientStart
                      : AppColors.surface,
                  width: sizing.r(3),
                ),
              ),
              child: Icon(
                switch (phase) {
                  AppUpdatePhase.installing => Icons.restart_alt_rounded,
                  AppUpdatePhase.starting ||
                  AppUpdatePhase.downloading => Icons.downloading_rounded,
                  AppUpdatePhase.failed => Icons.priority_high_rounded,
                  _ => Icons.arrow_upward_rounded,
                },
                size: sizing.r(17),
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Ring extends StatelessWidget {
  const _Ring({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}

/// "1.0.20 → 1.0.21": where the phone is and where the update takes it.
/// Just the new version when the installed one is unknown, and nothing when
/// neither is.
class _VersionJump extends StatelessWidget {
  const _VersionJump({required this.controller, this.onDark = false});

  final AppUpdateController controller;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    final next = controller.versionName;
    final now = controller.currentVersionName;
    if (next == null) return const SizedBox.shrink();

    final muted = onDark ? AppColors.onBrandMuted : AppColors.textSecondary;

    Widget pill(String text, {required bool highlight}) => Container(
      padding: EdgeInsets.symmetric(
        horizontal: sizing.spacingSm,
        vertical: sizing.r(5),
      ),
      decoration: BoxDecoration(
        color: highlight
            ? (onDark ? Colors.white : AppColors.primary)
            : (onDark ? AppColors.onBrandSurface : AppColors.surfaceMuted),
        borderRadius: BorderRadius.circular(sizing.radiusPill),
      ),
      child: Text(
        text,
        style: sizing.text.metaLabel.copyWith(
          fontWeight: FontWeight.w800,
          color: highlight
              ? (onDark ? AppPalette.dark.gradientStart : Colors.white)
              : muted,
        ),
      ),
    );

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (now != null && now != next) ...[
          pill(now, highlight: false),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: sizing.spacingXs),
            child: Icon(
              Icons.arrow_forward_rounded,
              size: sizing.iconXs,
              color: muted,
            ),
          ),
          pill(next, highlight: true),
        ] else
          pill(tr('Version {version}', {'version': next}), highlight: true),
      ],
    );
  }
}

/// The rounded block under the version: what is new, the download, or what
/// went wrong.
class _Panel extends StatelessWidget {
  const _Panel({required this.child, this.onDark = false, this.tone});

  final Widget child;
  final bool onDark;

  /// Tints the panel — the warning colour when the update failed.
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    final tone = this.tone;

    return Container(
      padding: EdgeInsets.all(sizing.cardPadding),
      decoration: BoxDecoration(
        color: onDark
            ? Colors.white.withValues(alpha: 0.08)
            : tone != null
            ? tone.withValues(alpha: 0.10)
            : AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(sizing.radiusLg),
        border: onDark
            ? Border.all(color: Colors.white.withValues(alpha: 0.12))
            : null,
      ),
      child: child,
    );
  }
}

class _WhatsNew extends StatelessWidget {
  const _WhatsNew({required this.notes, this.onDark = false});

  final List<String> notes;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    final points = notes.isEmpty
        ? [
            tr('Faster and smoother'),
            tr('Latest security fixes'),
            tr('New improvements'),
          ]
        : notes.take(4).toList();
    final accent = onDark ? const Color(0xFF5EE6C8) : AppColors.primaryVivid;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              Icons.auto_awesome_rounded,
              size: sizing.iconSm,
              color: accent,
            ),
            SizedBox(width: sizing.spacingXs),
            Text(
              tr('What’s new'),
              style: sizing.text.cardTitle.copyWith(
                fontWeight: FontWeight.w800,
                color: onDark ? AppColors.onBrand : AppColors.textPrimary,
              ),
            ),
          ],
        ),
        for (final point in points) ...[
          SizedBox(height: sizing.spacingSm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: EdgeInsets.only(top: sizing.r(1)),
                child: Icon(
                  Icons.check_circle_rounded,
                  size: sizing.r(18),
                  color: accent,
                ),
              ),
              SizedBox(width: sizing.spacingSm),
              Expanded(
                child: Text(
                  point,
                  style: sizing.text.bodySmall.copyWith(
                    color: onDark
                        ? AppColors.onBrand.withValues(alpha: 0.9)
                        : AppColors.textPrimary,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// The download: the percentage, a bar, and which of the three steps it is
/// on.
class _Progress extends StatelessWidget {
  const _Progress({required this.controller, this.onDark = false});

  final AppUpdateController controller;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    final phase = controller.phase;
    final starting = phase == AppUpdatePhase.starting;
    final step = phase == AppUpdatePhase.installing ? 1 : 0;
    final strong = onDark ? AppColors.onBrand : AppColors.textPrimary;
    final muted = onDark ? AppColors.onBrandMuted : AppColors.textSecondary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Text(
                starting
                    ? tr('Starting…')
                    : phase == AppUpdatePhase.installing
                    ? tr('Installing')
                    : tr('Downloading'),
                style: sizing.text.cardTitle.copyWith(
                  color: strong,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (!starting)
              Text(
                '${(controller.progress * 100).round()}%',
                style: sizing.text.amountTotal.copyWith(
                  color: strong,
                  fontSize: sizing.sp(22),
                ),
              ),
          ],
        ),
        SizedBox(height: sizing.spacingSm),
        UpdateProgressBar(
          controller: controller,
          onBrand: onDark,
          showLabel: false,
        ),
        SizedBox(height: sizing.spacingMd),
        Row(
          children: [
            for (final (index, label) in [
              tr('Download'),
              tr('Install'),
              tr('Restart'),
            ].indexed) ...[
              if (index > 0) SizedBox(width: sizing.spacingXs),
              Expanded(
                child: Row(
                  children: [
                    Icon(
                      index < step
                          ? Icons.check_circle_rounded
                          : index == step
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_unchecked_rounded,
                      size: sizing.r(16),
                      color: index <= step
                          ? (onDark
                                ? const Color(0xFF5EE6C8)
                                : AppColors.primary)
                          : muted,
                    ),
                    SizedBox(width: sizing.r(4)),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: sizing.text.metaLabel.copyWith(
                          color: index == step ? strong : muted,
                          fontWeight: index == step
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _FailedNote extends StatelessWidget {
  const _FailedNote();

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          Icons.wifi_off_rounded,
          size: sizing.iconMd,
          color: AppColors.warning,
        ),
        SizedBox(width: sizing.spacingSm),
        Expanded(
          child: Text(
            tr(
              'The download stopped. A steady Wi-Fi or mobile connection usually fixes it.',
            ),
            style: sizing.text.bodySmall.copyWith(
              color: AppColors.textPrimary,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.icon, required this.label, this.onDark = false});

  final IconData icon;
  final String label;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    const amber = Color(0xFFFBBF24);

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: sizing.spacingSm,
        vertical: sizing.r(5),
      ),
      decoration: BoxDecoration(
        color: amber.withValues(alpha: onDark ? 0.18 : 0.14),
        borderRadius: BorderRadius.circular(sizing.radiusPill),
        border: Border.all(color: amber.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: sizing.r(15), color: amber),
          SizedBox(width: sizing.r(4)),
          Text(
            label,
            style: sizing.text.metaLabel.copyWith(
              color: onDark ? amber : AppColors.warning,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }
}

/// One quiet line of reassurance under the button.
class _Footnote extends StatelessWidget {
  const _Footnote({this.onDark = false});

  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    final color = onDark ? AppColors.onBrandMuted : AppColors.textTertiary;

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.lock_outline_rounded, size: sizing.r(14), color: color),
        SizedBox(width: sizing.r(4)),
        Flexible(
          child: Text(
            tr('About a minute · Your account and records stay safe'),
            textAlign: TextAlign.center,
            style: sizing.text.metaLabel.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}

class _UpdateButton extends StatelessWidget {
  const _UpdateButton({
    required this.label,
    required this.icon,
    required this.onTap,
    this.onDark = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  /// White on the gate's dark sky; the brand gradient on a light sheet.
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    final radius = BorderRadius.circular(sizing.radiusMd);
    final foreground = onDark
        ? AppPalette.dark.gradientStart
        : AppColors.onBrand;

    // The shadow sits on its own box: drawn by Ink it shows as a square
    // patch behind the rounded corners.
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: (onDark ? Colors.black : AppColors.primary).withValues(
              alpha: 0.28,
            ),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: Ink(
          height: sizing.buttonHeight,
          decoration: BoxDecoration(
            color: onDark ? Colors.white : null,
            gradient: onDark ? null : AppColors.brandSweep,
            borderRadius: radius,
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: radius,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: sizing.iconSm, color: foreground),
                SizedBox(width: sizing.spacingXs),
                Text(
                  label,
                  style: sizing.text.buttonLabel.copyWith(
                    color: foreground,
                    fontWeight: FontWeight.w800,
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

/// The update, waiting on the profile once the sheet was put off — and its
/// progress once started from either place.
///
/// Absent with no update, and for a required one: the gate is on screen then.
class AppUpdateCard extends StatelessWidget {
  const AppUpdateCard({super.key});

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    final controller = sl<AppUpdateController>();

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        if (!controller.isVisible || controller.isRequired) {
          return const SizedBox.shrink();
        }

        final phase = controller.phase;
        final busy = _isBusy(phase);
        final failed = phase == AppUpdatePhase.failed;
        final version = controller.versionName;
        final radius = BorderRadius.circular(sizing.radiusLg);

        return Padding(
          padding: EdgeInsets.only(bottom: sizing.spacingMd),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: radius,
              gradient: LinearGradient(
                colors: [
                  AppColors.primary.withValues(alpha: 0.12),
                  AppColors.primary.withValues(alpha: 0.04),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.25),
              ),
            ),
            padding: EdgeInsets.all(sizing.cardPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    SizedBox.square(
                      dimension: sizing.r(48),
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          AppLogoTile(size: sizing.r(48)),
                          Positioned(
                            right: -sizing.r(5),
                            bottom: -sizing.r(5),
                            child: Container(
                              width: sizing.r(22),
                              height: sizing.r(22),
                              decoration: BoxDecoration(
                                color: failed
                                    ? AppColors.warning
                                    : AppColors.successStrong,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppColors.surface,
                                  width: sizing.r(2),
                                ),
                              ),
                              child: Icon(
                                failed
                                    ? Icons.priority_high_rounded
                                    : busy
                                    ? Icons.downloading_rounded
                                    : Icons.arrow_upward_rounded,
                                size: sizing.r(13),
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(width: sizing.spacingMd),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppUpdateSheet._title(controller),
                            style: sizing.text.cardTitle.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          SizedBox(height: sizing.r(2)),
                          Text(
                            busy || failed
                                ? AppUpdateSheet._subtitle(controller)
                                : version != null
                                ? tr('Version {version} is available.', {
                                    'version': version,
                                  })
                                : tr(
                                    'A newer version of the app is available.',
                                  ),
                            style: sizing.text.metaLabel.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!busy) ...[
                      SizedBox(width: sizing.spacingSm),
                      _CardButton(
                        label: failed ? tr('Retry') : tr('Update'),
                        onTap: controller.start,
                      ),
                    ],
                  ],
                ),
                if (busy) ...[
                  SizedBox(height: sizing.spacingMd),
                  UpdateProgressBar(controller: controller),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _CardButton extends StatelessWidget {
  const _CardButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    final radius = BorderRadius.circular(sizing.radiusPill);

    return Material(
      color: Colors.transparent,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          gradient: AppColors.brandSweep,
          borderRadius: radius,
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: sizing.spacingMd,
              vertical: sizing.spacingXs + sizing.r(2),
            ),
            child: Text(
              label,
              style: sizing.text.metaLabel.copyWith(
                color: AppColors.onBrand,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The download's bar, with its percentage beside it unless [showLabel] is
/// off.
class UpdateProgressBar extends StatelessWidget {
  const UpdateProgressBar({
    super.key,
    required this.controller,
    this.onBrand = false,
    this.showLabel = true,
  });

  final AppUpdateController controller;

  /// On the dark sky rather than a plain surface.
  final bool onBrand;
  final bool showLabel;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    final starting = controller.phase == AppUpdatePhase.starting;
    final value = starting ? null : controller.progress;
    final track = onBrand
        ? Colors.white.withValues(alpha: 0.14)
        : AppColors.primary.withValues(alpha: 0.12);
    final fill = onBrand ? const Color(0xFF5EE6C8) : AppColors.primary;
    final label = onBrand ? AppColors.onBrand : AppColors.textPrimary;

    return Row(
      children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(sizing.radiusPill),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: value ?? 0),
              duration: const Duration(milliseconds: 300),
              builder: (context, animated, _) => LinearProgressIndicator(
                value: value == null ? null : animated,
                minHeight: sizing.r(8),
                backgroundColor: track,
                valueColor: AlwaysStoppedAnimation(fill),
              ),
            ),
          ),
        ),
        if (showLabel) ...[
          SizedBox(width: sizing.spacingSm),
          SizedBox(
            width: sizing.r(44),
            child: Text(
              starting ? '…' : '${(controller.progress * 100).round()}%',
              textAlign: TextAlign.end,
              style: sizing.text.cardTitle.copyWith(
                color: label,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

bool _isBusy(AppUpdatePhase phase) =>
    phase == AppUpdatePhase.starting ||
    phase == AppUpdatePhase.downloading ||
    phase == AppUpdatePhase.installing;
