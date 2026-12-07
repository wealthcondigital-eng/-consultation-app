import 'package:flutter/material.dart';

import '../../../../core/l10n/tr.dart';
import '../../../../core/responsive/app_sizing.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/remote_avatar.dart';
import '../../domain/entities/doctor.dart';

/// A doctor in the listing: who they are on top — photo with a presence dot,
/// name, speciality, and experience, rating and availability as chips — and a
/// tinted footer with the fee and the way to book.
class DoctorListCard extends StatelessWidget {
  const DoctorListCard({
    super.key,
    required this.doctor,
    required this.onBook,
    this.onTap,
    this.actionLabel,
  });

  final Doctor doctor;
  final VoidCallback onBook;
  final VoidCallback? onTap;

  /// Overrides the button's label where booking does something other than
  /// putting an appointment in the diary.
  final String? actionLabel;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    final radius = BorderRadius.circular(sizing.radiusLg);

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: AppColors.isDark
                ? const Color(0x33000000)
                : const Color(0x0F0A2E30),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: AppColors.surface,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(
                width: sizing.hairline,
                color: AppColors.border,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    sizing.cardPadding,
                    sizing.cardPadding,
                    sizing.cardPadding,
                    sizing.spacingSm,
                  ),
                  child: _Identity(doctor: doctor, showChevron: onTap != null),
                ),
                _Footer(
                  fee: doctor.formattedFee,
                  actionLabel: actionLabel ?? 'Book Appointment',
                  onBook: onBook,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Fee and booking button on a tinted strip, side by side when they fit and
/// stacked when they do not — the label is too long to sit beside the fee on a
/// small phone.
class _Footer extends StatelessWidget {
  const _Footer({
    required this.fee,
    required this.actionLabel,
    required this.onBook,
  });

  final String fee;
  final String actionLabel;
  final VoidCallback onBook;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;

    return Container(
      padding: EdgeInsets.fromLTRB(
        sizing.cardPadding,
        sizing.spacingSm,
        sizing.cardPadding,
        sizing.spacingSm,
      ),
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        border: Border(
          top: BorderSide(width: sizing.hairline, color: AppColors.border),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final feeBlock = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(tr('Consultation Fee'), style: sizing.text.fieldCaption),
              SizedBox(height: sizing.spacingXxs * 0.5),
              Text(
                fee,
                style: sizing.text.listTitle.copyWith(
                  color: AppColors.primaryDeep,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          );

          final button = AppButton.primary(
            label: actionLabel,
            size: AppButtonSize.compact,
            onPressed: onBook,
          );

          if (constraints.maxWidth < sizing.w(260)) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                feeBlock,
                SizedBox(height: sizing.spacingSm),
                button,
              ],
            );
          }

          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              feeBlock,
              SizedBox(width: sizing.spacingSm),
              Flexible(child: button),
            ],
          );
        },
      ),
    );
  }
}

class _Identity extends StatelessWidget {
  const _Identity({required this.doctor, required this.showChevron});

  final Doctor doctor;
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    final avatar = sizing.r(60);
    final available = doctor.isAvailableNow;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            RemoteAvatar(
              path: doctor.photoUrl,
              initials: initialsOf(doctor.name),
              size: avatar,
              semanticLabel: doctor.name,
            ),
            if (available)
              Positioned(
                right: 0,
                bottom: sizing.r(2),
                child: Semantics(
                  label: tr('Available now'),
                  child: Container(
                    width: sizing.r(15),
                    height: sizing.r(15),
                    decoration: BoxDecoration(
                      color: AppColors.success,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppColors.surface,
                        width: sizing.r(2.5),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        SizedBox(width: sizing.spacingSm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                doctor.name,
                style: sizing.text.listTitle.copyWith(
                  fontWeight: FontWeight.w800,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              SizedBox(height: sizing.r(1)),
              Text(
                tr(doctor.speciality),
                style: sizing.text.bodySmall.copyWith(
                  color: AppColors.primaryVivid,
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              SizedBox(height: sizing.spacingXs),
              Wrap(
                spacing: sizing.spacingXxs + 2,
                runSpacing: sizing.spacingXxs,
                children: [
                  _Chip(
                    icon: Icons.work_history_rounded,
                    label: doctor.experienceLabel,
                  ),
                  _Chip(
                    icon: Icons.star_rounded,
                    iconColor: AppColors.ratingStar,
                    label: doctor.formattedRating,
                  ),
                  if (available)
                    _Chip(
                      label: tr('Available now'),
                      foreground: AppColors.successStrong,
                      background: AppColors.successSurface,
                    ),
                ],
              ),
            ],
          ),
        ),
        if (showChevron)
          Icon(
            Icons.chevron_right_rounded,
            size: sizing.iconMd,
            color: AppColors.textTertiary,
          ),
      ],
    );
  }
}

/// A small rounded fact under the name: `15 yrs Exp`, `★ 4.9`.
class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    this.icon,
    this.iconColor,
    this.foreground,
    this.background,
  });

  final String label;
  final IconData? icon;
  final Color? iconColor;
  final Color? foreground;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    final icon = this.icon;
    final foreground = this.foreground ?? AppColors.textSecondary;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: sizing.spacingXs,
        vertical: sizing.r(3),
      ),
      decoration: BoxDecoration(
        color: background ?? AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(sizing.radiusPill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(
              icon,
              size: sizing.iconXs * 0.8,
              color: iconColor ?? foreground,
            ),
            SizedBox(width: sizing.r(3)),
          ],
          Text(
            label,
            style: sizing.text.metaLabel.copyWith(
              color: foreground,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
