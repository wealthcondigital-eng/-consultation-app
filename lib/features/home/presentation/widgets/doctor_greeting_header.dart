import 'package:flutter/material.dart';

import '../../../../core/format/app_date_format.dart';
import '../../../../core/responsive/app_sizing.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/remote_avatar.dart';
import '../../../notifications/presentation/widgets/notification_bell.dart';
import '../../../../core/l10n/tr.dart';
import 'aurora_header.dart';

/// The top of the doctor's home: who they are, whether they can be reached,
/// and what kind of doctor the app is presenting them as.
///
/// The counterpart of `PatientGreetingHeader` — the same aurora, the same
/// capsule — so a doctor who is also a patient does not move between two apps.
/// Kept compact: the presence dial straight below is the doctor's real
/// headline, and the wave hands over to it.
class DoctorGreetingHeader extends StatelessWidget {
  const DoctorGreetingHeader({
    super.key,
    required this.doctorName,
    required this.speciality,
    required this.isOnline,
    required this.onOpenProfile,
    this.photoPath,
    this.now,
  });

  /// Including the title, e.g. `Dr. Amit Verma`.
  final String doctorName;

  final String speciality;

  /// Drawn as a dot on the photo, so the state is readable even with the
  /// dial scrolled out of view.
  final bool isOnline;

  final VoidCallback onOpenProfile;

  /// The API path the photo is served from, or null when there is none.
  final String? photoPath;

  /// Pinned in a test so the greeting does not depend on when it runs.
  final DateTime? now;

  /// `Good morning` / `Good afternoon` / `Good evening`.
  static String greetingFor(DateTime time) {
    final hour = time.hour;
    if (hour >= 5 && hour < 12) return 'Good morning';
    if (hour >= 12 && hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    final time = now ?? DateTime.now();
    final name = doctorName.trim().isEmpty ? tr('Doctor') : doctorName.trim();

    return AuroraBackdrop(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          sizing.screenPaddingH,
          sizing.spacingMd,
          sizing.screenPaddingH,
          sizing.spacingSm,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Flexible(
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: IdentityCapsule(
                      greeting: tr(greetingFor(time)),
                      name: name,
                      photoPath: photoPath,
                      initials: initialsOf(name),
                      isOnline: isOnline,
                      onTap: onOpenProfile,
                    ),
                  ),
                ),
                SizedBox(width: sizing.spacingSm),
                const NotificationBell(),
              ],
            ),
            SizedBox(height: sizing.spacingLg),
            AuroraDateLine(
              label:
                  '${AppDateFormat.weekdayShort(time)}, '
                  '${AppDateFormat.dayMonth(time)}',
            ),
            SizedBox(height: sizing.spacingXs),
            Text(
              tr('Your practice today'),
              style: sizing.text.headline.copyWith(
                color: AppColors.onBrand,
                fontSize: sizing.sp(24),
                fontWeight: FontWeight.w800,
                height: 1.15,
                letterSpacing: -0.3,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            if (speciality.trim().isNotEmpty) ...[
              SizedBox(height: sizing.spacingSm),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: AuroraChip(
                  icon: Icons.medical_services_rounded,
                  label: tr(speciality.trim()),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
