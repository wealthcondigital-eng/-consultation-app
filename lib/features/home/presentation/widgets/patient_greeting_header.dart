import 'package:flutter/material.dart';

import '../../../../core/format/app_date_format.dart';
import '../../../../core/responsive/app_sizing.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../notifications/presentation/widgets/notification_bell.dart';
import '../../../../core/l10n/tr.dart';
import 'aurora_header.dart';

/// The top of the patient dashboard: who they are, and where to start.
///
/// Set on the [AuroraBackdrop] — the brand teal lit by soft glows and cut off
/// by a wave — with the patient as one frosted capsule at the top, the bell
/// beside it, the day, and the question the screen exists to answer. The
/// search bar floats across the wave, half on the aurora and half on the page,
/// so it reads as the bridge from "what do you need" to the options below.
///
/// The running totals that used to sit here — consults, doctors seen, money
/// spent — are a record, and they live on the profile.
class PatientGreetingHeader extends StatelessWidget {
  const PatientGreetingHeader({
    super.key,
    required this.firstName,
    required this.onOpenProfile,
    this.onSearch,
    this.avatarPath,
    this.initials,
    this.now,
  });

  /// What to call them. Null before onboarding has a name to use.
  final String? firstName;

  final VoidCallback onOpenProfile;

  /// Opens the doctor directory. Hides the search bar when null.
  final VoidCallback? onSearch;

  /// The API path the photo is served from, or null when there is none.
  final String? avatarPath;

  /// One or two letters. Null before the patient has a name on file, which is
  /// when the glyph is shown instead.
  final String? initials;

  /// Injectable so a test can pin the time of day.
  final DateTime? now;

  /// `Good morning` / `Good afternoon` / `Good evening`.
  static String salutationAt(DateTime time) => switch (time.hour) {
    < 5 => 'Good evening',
    < 12 => 'Good morning',
    < 17 => 'Good afternoon',
    _ => 'Good evening',
  };

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    final time = now ?? DateTime.now();
    final name = firstName?.trim();
    final hasName = name != null && name.isNotEmpty;
    final search = onSearch;

    // The same build as the doctor's header — capsule and bell, the day, then
    // the wave — with the patient's question and the search under the day.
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
                      greeting: tr(salutationAt(time)),
                      name: hasName ? name : tr('there'),
                      photoPath: avatarPath,
                      initials: initials,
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
              tr('How can we help you today?'),
              style: sizing.text.headline.copyWith(
                color: AppColors.onBrand,
                fontSize: sizing.sp(26),
                fontWeight: FontWeight.w800,
                height: 1.15,
                letterSpacing: -0.3,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            SizedBox(height: sizing.spacingXs),
            Text(
              tr('Verified doctors, ready when you are.'),
              style: sizing.text.cardSubtitle.copyWith(
                color: AppColors.onBrand.withValues(alpha: 0.82),
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            if (search != null) ...[
              SizedBox(height: sizing.spacingMd),
              _SearchBar(onTap: search),
            ],
          ],
        ),
      ),
    );
  }
}

/// A search field that is really a button: tapping it opens the directory,
/// which has the real search box and the filters.
class _SearchBar extends StatelessWidget {
  const _SearchBar({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    final radius = BorderRadius.circular(sizing.radiusPill);

    return Semantics(
      button: true,
      label: tr('Search doctors'),
      excludeSemantics: true,
      // Floating: a soft shadow under it, so it sits above both the aurora and
      // the page rather than belonging to either.
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: [
            BoxShadow(
              color: AppColors.isDark
                  ? const Color(0x66000000)
                  : const Color(0x2E0A2E30),
              blurRadius: 22,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Material(
          color: AppColors.surface,
          borderRadius: radius,
          child: InkWell(
            onTap: onTap,
            borderRadius: radius,
            child: Container(
              height: sizing.inputHeight,
              padding: EdgeInsetsDirectional.only(
                start: sizing.spacingMd,
                end: sizing.r(6),
              ),
              decoration: BoxDecoration(
                borderRadius: radius,
                border: Border.all(
                  color: AppColors.border,
                  width: sizing.hairline,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.search_rounded,
                    size: sizing.iconMd,
                    color: AppColors.textTertiary,
                  ),
                  SizedBox(width: sizing.spacingSm),
                  Expanded(
                    child: Text(
                      tr('Search doctors, specialities…'),
                      style: sizing.text.fieldPlaceholder,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  // The filters, as a round brand button at the end of the
                  // pill.
                  Container(
                    width: sizing.inputHeight - sizing.r(12),
                    height: sizing.inputHeight - sizing.r(12),
                    decoration: BoxDecoration(
                      gradient: AppColors.brandSweep,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.tune_rounded,
                      size: sizing.iconSm,
                      color: AppColors.onBrand,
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
