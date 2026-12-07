import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/l10n/tr.dart';
import '../../../../core/responsive/app_sizing.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_status_view.dart';
import '../../../../core/widgets/app_switch_row.dart';
import '../../../../core/widgets/app_top_bar.dart';
import '../../../../core/widgets/app_version_label.dart';
import '../../../../core/widgets/appearance_row.dart';
import '../../../../core/widgets/language_row.dart';
import '../../../../core/widgets/responsive_page.dart';
import '../../domain/entities/notification_settings.dart';
import '../controllers/patient_settings_controller.dart';
import '../widgets/profile_section.dart';
import '../../../../core/widgets/app_snackbar.dart';

/// Settings: what the patient agrees to be contacted about, and how the app
/// looks and speaks.
///
/// Every switch here is a real preference the backend acts on. A settings
/// screen full of rows that only remember themselves is worse than no settings
/// screen, because it makes a promise the platform then breaks.
class PatientSettingsScreen extends StatefulWidget {
  const PatientSettingsScreen({super.key});

  @override
  State<PatientSettingsScreen> createState() => _PatientSettingsScreenState();
}

class _PatientSettingsScreenState extends State<PatientSettingsScreen> {
  late final PatientSettingsController _controller =
      sl<PatientSettingsController>();

  @override
  void initState() {
    super.initState();
    _controller
      ..addListener(_onChanged)
      ..load();
  }

  @override
  void dispose() {
    _controller
      ..removeListener(_onChanged)
      ..dispose();
    super.dispose();
  }

  /// Surfaces a change the backend refused. The switch has already reverted by
  /// the time this runs.
  void _onChanged() {
    final message = _controller.errorMessage;
    if (message == null || !mounted) return;

    _controller.acknowledgeError();
    AppSnackBar.error(context, message);
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppColors.overlayOnCanvas.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: AppColors.canvas,
        systemNavigationBarIconBrightness: AppColors.navIconBrightness,
      ),
      child: ResponsivePage(
        backgroundColor: AppColors.canvas,
        scrollable: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AppTopBar(
              title: 'Settings',
              variant: AppTopBarVariant.outlined,
            ),
            Expanded(
              child: ListenableBuilder(
                listenable: _controller,
                builder: (context, _) => _Body(controller: _controller),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.controller});

  final PatientSettingsController controller;

  static IconData _iconOf(PatientNotificationToggle toggle) => switch (toggle) {
    PatientNotificationToggle.consultationReminders => Icons.videocam_rounded,
    PatientNotificationToggle.chatMessages => Icons.chat_bubble_rounded,
    PatientNotificationToggle.promotions => Icons.local_offer_rounded,
    PatientNotificationToggle.emailUpdates => Icons.mail_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;

    if (controller.isInitialLoad) {
      return const Center(child: CircularProgressIndicator());
    }

    // Only when the *read* failed. A failed write leaves the rows on screen
    // and puts its message in a snackbar — the settings are still perfectly
    // readable, and replacing them with an error page would lose them.
    final readError = controller.hasLoaded ? null : controller.errorMessage;
    if (readError != null) {
      return AppErrorView(message: readError, onRetry: controller.load);
    }

    final toggles = PatientNotificationToggle.values;
    final onCount = toggles.where((t) => t.from(controller.settings)).length;

    return ListView(
      padding: EdgeInsets.fromLTRB(
        sizing.screenPaddingH,
        sizing.spacingSm,
        sizing.screenPaddingH,
        sizing.spacingXxl,
      ),
      children: [
        _Summary(onCount: onCount, total: toggles.length),
        SizedBox(height: sizing.spacingLg),
        ProfileSection(
          title: 'Notifications',
          child: ProfileCard(
            padded: false,
            children: [
              for (final (index, toggle) in toggles.indexed)
                AppSwitchRow(
                  icon: _iconOf(toggle),
                  label: toggle.label,
                  description: toggle.description,
                  value: toggle.from(controller.settings),
                  isBusy: controller.pending == toggle,
                  // Every row locks while any one is in flight, so two writes
                  // cannot race and land in the opposite order.
                  onChanged: controller.pending == null
                      ? (_) => controller.toggle(toggle)
                      : null,
                  showDivider: index < toggles.length - 1,
                ),
            ],
          ),
        ),
        SizedBox(height: sizing.spacingXl),
        // The app's own look and language. They used to sit on the profile,
        // between the medical record and the legal pages; they are settings,
        // so they are here.
        const ProfileSection(
          title: 'Preferences',
          child: ProfileCard(
            padded: false,
            children: [LanguageRow(), AppearanceRow(showDivider: false)],
          ),
        ),
        SizedBox(height: sizing.spacingXl),
        const _PrivacyNote(),
        SizedBox(height: sizing.spacingXl),
        const AppVersionLabel(),
      ],
    );
  }
}

/// The screen's headline: what it controls, and how much of it is on.
class _Summary extends StatelessWidget {
  const _Summary({required this.onCount, required this.total});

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

/// Where the rest of the settings are, and why they are not here.
///
/// A screen with a few switches invites the question "is that all?". Saying
/// what lives elsewhere — the phone number that is the account's identity, the
/// medical record — is cheaper than a support conversation.
class _PrivacyNote extends StatelessWidget {
  const _PrivacyNote();

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(sizing.cardPadding),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(sizing.radiusLg),
        border: Border.all(color: AppColors.border, width: sizing.hairline),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: sizing.r(36),
            height: sizing.r(36),
            decoration: BoxDecoration(
              color: AppColors.successStrong.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(sizing.radiusSm),
            ),
            child: Icon(
              Icons.verified_user_rounded,
              size: sizing.iconSm,
              color: AppColors.successStrong,
            ),
          ),
          SizedBox(width: sizing.spacingSm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr('Your data stays private'),
                  style: sizing.text.cardTitle,
                ),
                SizedBox(height: sizing.spacingXxs),
                Text(
                  tr(
                    'Edit your name and details from your profile, and your '
                    'reports from Medical Records. Your phone number is your '
                    'sign-in and cannot be changed here.',
                  ),
                  style: sizing.text.metaLabel.copyWith(
                    color: AppColors.textSecondary,
                    height: 1.4,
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
