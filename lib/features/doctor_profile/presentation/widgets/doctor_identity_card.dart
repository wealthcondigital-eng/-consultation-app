import 'package:flutter/material.dart';

import '../../../../core/l10n/tr.dart';
import '../../../../core/responsive/app_sizing.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_shadows.dart';
import '../../../../core/widgets/remote_avatar.dart';
import '../../../home/domain/entities/doctor_dashboard.dart';
import '../../../profile/presentation/widgets/profile_kit.dart';

/// Who the doctor is, at the top of their profile: photo, name, speciality,
/// whether they are taking calls, and today's four figures underneath.
///
/// The same card the patient's profile opens with — see `PatientProfileView`
/// — so a doctor who is also a patient sees one app. What is specific to a
/// doctor stays here: the online chip and the day's figures.
class DoctorIdentityCard extends StatelessWidget {
  const DoctorIdentityCard({
    super.key,
    required this.dashboard,
    required this.onEdit,
    required this.onChangePhoto,
    this.isSavingPhoto = false,
  });

  final DoctorDashboard dashboard;
  final VoidCallback onEdit;

  /// Opens the camera-or-gallery sheet.
  final VoidCallback onChangePhoto;

  /// True while a photo is in flight. The spinner sits over the avatar rather
  /// than over the card.
  final bool isSavingPhoto;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    final name = dashboard.doctorName.trim();
    final speciality = dashboard.speciality.trim();

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(sizing.radiusLg),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.all(sizing.cardPadding),
            child: Row(
              children: [
                _Photo(
                  dashboard: dashboard,
                  isSaving: isSavingPhoto,
                  onTap: onChangePhoto,
                ),
                SizedBox(width: sizing.spacingMd),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name.isEmpty ? tr('Your profile') : name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: sizing.text.cardTitle.copyWith(
                          fontSize: sizing.sp(19),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (speciality.isNotEmpty) ...[
                        SizedBox(height: sizing.r(2)),
                        Text(
                          speciality,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: sizing.text.metaLabel.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                      SizedBox(height: sizing.spacingXs),
                      // Two facts answering different questions: whether
                      // patients can reach this doctor *now*, and whether a
                      // reviewer has accepted their credentials at all.
                      Wrap(
                        spacing: sizing.spacingXs,
                        runSpacing: sizing.spacingXxs,
                        children: [
                          ProfileChip(
                            icon: dashboard.isOnline
                                ? Icons.podcasts_rounded
                                : Icons.do_not_disturb_on_rounded,
                            label: tr(
                              dashboard.isOnline ? 'Online' : 'Offline',
                            ),
                            tint: dashboard.isOnline
                                ? AppColors.success
                                : AppColors.textSecondary,
                          ),
                          ProfileChip(
                            icon: Icons.verified_rounded,
                            label: tr('Verified'),
                            tint: AppColors.primaryVivid,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                SizedBox(width: sizing.spacingXs),
                ProfileEditButton(onTap: onEdit),
              ],
            ),
          ),
          Divider(
            height: sizing.hairline,
            thickness: sizing.hairline,
            color: AppColors.dividerFaint,
          ),
          _TodayStrip(stats: dashboard.stats),
        ],
      ),
    );
  }
}

/// The photo. Tapping it opens the camera-or-gallery sheet.
class _Photo extends StatelessWidget {
  const _Photo({
    required this.dashboard,
    required this.isSaving,
    required this.onTap,
  });

  final DoctorDashboard dashboard;
  final bool isSaving;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    final size = sizing.r(72);

    return Semantics(
      button: true,
      label: tr('Change photo'),
      child: GestureDetector(
        onTap: isSaving ? null : onTap,
        child: Stack(
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppColors.primarySurface,
                  width: sizing.r(3),
                ),
              ),
              child: RemoteAvatar(
                path: dashboard.photoUrl,
                initials: initialsOf(dashboard.doctorName),
                size: size,
                semanticLabel: tr('{name} profile photo', {
                  'name': dashboard.doctorName,
                }),
              ),
            ),
            if (isSaving)
              Positioned.fill(
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.black38,
                  ),
                  child: Center(
                    child: SizedBox.square(
                      dimension: sizing.iconSm,
                      child: const CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation(Colors.white),
                      ),
                    ),
                  ),
                ),
              )
            else
              // A small camera badge: the photo is changed right here.
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  width: sizing.r(24),
                  height: sizing.r(24),
                  decoration: BoxDecoration(
                    color: AppColors.primaryVivid,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColors.surface,
                      width: sizing.r(2),
                    ),
                  ),
                  child: Icon(
                    Icons.photo_camera_rounded,
                    size: sizing.r(12),
                    color: Colors.white,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Today's consults, patients, billing and rating, in one row across the
/// bottom of the card — the same place the patient's card keeps its figures.
class _TodayStrip extends StatelessWidget {
  const _TodayStrip({required this.stats});

  final DoctorDayStats stats;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    final divider = Container(
      width: sizing.hairline,
      margin: EdgeInsets.symmetric(vertical: sizing.spacingSm),
      color: AppColors.dividerFaint,
    );

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _Figure(
              icon: Icons.check_circle_rounded,
              tint: AppColors.primaryVivid,
              value: '${stats.consults}',
              label: 'Consults',
            ),
          ),
          divider,
          Expanded(
            child: _Figure(
              icon: Icons.groups_rounded,
              tint: AppColors.success,
              value: '${stats.patients}',
              label: 'Patients',
            ),
          ),
          divider,
          Expanded(
            child: _Figure(
              icon: Icons.payments_rounded,
              tint: AppColors.warning,
              value: stats.earningsLabel,
              label: 'Billed today',
            ),
          ),
          divider,
          Expanded(
            child: _Figure(
              icon: Icons.star_rounded,
              tint: AppColors.ratingStar,
              value: stats.ratingLabel,
              label: 'Rating',
            ),
          ),
        ],
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({
    required this.icon,
    required this.tint,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final Color tint;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: sizing.spacingXxs,
        vertical: sizing.spacingSm,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: sizing.iconSm, color: tint),
          SizedBox(height: sizing.spacingXxs),
          // Scaled down rather than cut: `₹12,600` must stay whole on a
          // 320pt phone.
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              style: sizing.text.cardTitle.copyWith(
                color: AppColors.textPrimary,
                fontSize: sizing.sp(17),
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          SizedBox(height: sizing.r(2)),
          Text(
            tr(label),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: sizing.text.metaLabel.copyWith(
              color: AppColors.textSecondary,
              fontSize: sizing.sp(11),
            ),
          ),
        ],
      ),
    );
  }
}

/// `Dr. Amit Verma` -> `AV`. The title is dropped: every doctor has one, so a
/// circle full of `D`s tells you nothing.
String initialsOf(String name) {
  const titles = {'dr', 'dr.', 'prof', 'prof.', 'mr', 'mr.', 'mrs', 'mrs.'};
  final words = name
      .split(RegExp(r'\s+'))
      .where((word) => word.isNotEmpty && !titles.contains(word.toLowerCase()))
      .toList();

  if (words.isEmpty) return '?';

  final first = words.first[0];
  final last = words.length > 1 ? words.last[0] : '';
  return '$first$last'.toUpperCase();
}
