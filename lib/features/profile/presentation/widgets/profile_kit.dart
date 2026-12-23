import 'package:flutter/material.dart';

import '../../../../core/l10n/tr.dart';
import '../../../../core/responsive/app_sizing.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_shadows.dart';
import '../../../home/presentation/widgets/aurora_header.dart';

/// The pieces both profiles — patient and doctor — are built from, so the two
/// screens stay one design rather than drifting apart.

/// The top of a profile: a short aurora band with the screen's name and the
/// settings gear, and [card] lifted half onto it.
class ProfileAuroraHeader extends StatelessWidget {
  const ProfileAuroraHeader({
    super.key,
    required this.title,
    required this.onSettings,
    required this.card,
  });

  final String title;
  final VoidCallback onSettings;
  final Widget card;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    // Zero unless the page runs up behind the status bar; then the band
    // grows by the bar's height and the aurora pads the rest by it.
    final statusBar = MediaQuery.paddingOf(context).top;

    return Stack(
      children: [
        // The band is behind the top half of the card, so its height is
        // fixed and the card decides the header's height.
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: sizing.r(150) + statusBar,
          child: AuroraBackdrop(
            waveDepth: sizing.r(26),
            child: const SizedBox.expand(),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            sizing.screenPaddingH,
            sizing.spacingSm + statusBar,
            sizing.screenPaddingH,
            0,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      tr(title),
                      style: sizing.text.headline.copyWith(
                        color: AppColors.onBrand,
                        fontSize: sizing.sp(22),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  ProfileFrostedIconButton(
                    icon: Icons.settings_rounded,
                    tooltip: tr('Settings'),
                    onTap: onSettings,
                  ),
                ],
              ),
              SizedBox(height: sizing.spacingMd),
              card,
            ],
          ),
        ),
      ],
    );
  }
}

/// The round pencil on an identity card.
class ProfileEditButton extends StatelessWidget {
  const ProfileEditButton({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;

    return Tooltip(
      message: tr('Edit profile'),
      child: Material(
        color: AppColors.primarySurface,
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox.square(
            dimension: sizing.r(40),
            child: Icon(
              Icons.edit_rounded,
              size: sizing.iconSm,
              color: AppColors.primaryVivid,
            ),
          ),
        ),
      ),
    );
  }
}

/// A small tinted fact under a name: blood group, age, online, verified.
class ProfileChip extends StatelessWidget {
  const ProfileChip({
    super.key,
    required this.icon,
    required this.label,
    required this.tint,
  });

  final IconData icon;
  final String label;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: sizing.spacingXs,
        vertical: sizing.r(3),
      ),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(sizing.radiusPill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: sizing.r(14), color: tint),
          SizedBox(width: sizing.r(4)),
          Text(
            label,
            style: sizing.text.metaLabel.copyWith(
              color: tint,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Two tiles side by side, the same height whichever has the longer text.
class ProfileTileRow extends StatelessWidget {
  const ProfileTileRow({super.key, required this.left, required this.right});

  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: left),
          SizedBox(width: context.sizing.spacingSm),
          Expanded(child: right),
        ],
      ),
    );
  }
}

/// One of the places people come to the profile for, as a tile: one tap, and
/// readable at a glance.
class ProfileQuickTile extends StatelessWidget {
  const ProfileQuickTile({
    super.key,
    required this.icon,
    required this.tint,
    required this.label,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color tint;
  final String label;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    final radius = BorderRadius.circular(sizing.radiusLg);

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: AppShadows.card,
      ),
      child: Material(
        color: AppColors.surface,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.all(sizing.spacingMd),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: sizing.r(40),
                      height: sizing.r(40),
                      decoration: BoxDecoration(
                        color: tint.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(sizing.radiusMd),
                      ),
                      child: Icon(icon, size: sizing.iconSm, color: tint),
                    ),
                    const Spacer(),
                    Icon(
                      Icons.arrow_forward_rounded,
                      size: sizing.iconXs,
                      color: AppColors.textTertiary,
                    ),
                  ],
                ),
                SizedBox(height: sizing.spacingSm),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: sizing.text.cardTitle.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: sizing.r(2)),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: sizing.text.metaLabel.copyWith(
                    color: AppColors.textSecondary,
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

/// Soft red rather than an outline: clearly the way out, without shouting
/// louder than everything above it.
class ProfileLogoutButton extends StatelessWidget {
  const ProfileLogoutButton({
    super.key,
    required this.isBusy,
    required this.onPressed,
  });

  final bool isBusy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    final radius = BorderRadius.circular(sizing.radiusMd);

    return Material(
      color: AppColors.dangerSurface,
      borderRadius: radius,
      child: InkWell(
        onTap: isBusy ? null : onPressed,
        borderRadius: radius,
        child: SizedBox(
          height: sizing.buttonHeight,
          child: Center(
            child: isBusy
                ? SizedBox.square(
                    dimension: sizing.iconSm,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation(AppColors.danger),
                    ),
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.logout_rounded,
                        size: sizing.iconSm,
                        color: AppColors.danger,
                      ),
                      SizedBox(width: sizing.spacingXs),
                      Text(
                        tr('Logout'),
                        style: sizing.text.buttonLabel.copyWith(
                          color: AppColors.danger,
                          fontWeight: FontWeight.w700,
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

/// A round, frosted button on the aurora band.
class ProfileFrostedIconButton extends StatelessWidget {
  const ProfileFrostedIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;

    return Tooltip(
      message: tooltip,
      child: Material(
        color: AppColors.onBrandSurface,
        shape: CircleBorder(side: BorderSide(color: AppColors.onBrandBorder)),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox.square(
            dimension: sizing.r(42),
            child: Icon(icon, size: sizing.iconMd, color: AppColors.onBrand),
          ),
        ),
      ),
    );
  }
}

/// A settings screen's headline: what it controls, and how much of it is on.
class ProfileSettingsSummary extends StatelessWidget {
  const ProfileSettingsSummary({
    super.key,
    required this.onCount,
    required this.total,
  });

  final int onCount;
  final int total;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;

    return Container(
      padding: EdgeInsets.all(sizing.spacingMd),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(sizing.radiusLg),
        gradient: LinearGradient(
          colors: [AppPalette.dark.gradientStart, AppPalette.dark.gradientEnd],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: sizing.r(48),
            height: sizing.r(48),
            decoration: BoxDecoration(
              color: AppColors.onBrandSurface,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.onBrandBorder),
            ),
            child: Icon(
              Icons.tune_rounded,
              size: sizing.iconMd,
              color: AppColors.onBrand,
            ),
          ),
          SizedBox(width: sizing.spacingSm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr('Make the app work your way'),
                  style: sizing.text.cardTitle.copyWith(
                    color: AppColors.onBrand,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: sizing.r(2)),
                Text(
                  tr('{on} of {total} notifications on', {
                    'on': '$onCount',
                    'total': '$total',
                  }),
                  style: sizing.text.metaLabel.copyWith(
                    color: AppColors.onBrandMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
