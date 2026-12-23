import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/widgets/status_bar_area.dart';
import '../../../../core/l10n/tr.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/media/profile_photo_picker.dart';
import '../../../../core/responsive/app_sizing.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_confirm_dialog.dart';
import '../../../../core/update/app_update_prompt.dart';
import '../../../../core/widgets/app_refresh_indicator.dart';
import '../../../../core/widgets/app_version_label.dart';
import '../../../../core/widgets/responsive_page.dart';
import '../../../doctor_onboarding/domain/entities/doctor_availability.dart';
import '../../../doctor_onboarding/presentation/screens/practice_setup_screen.dart'
    show feeSummaryText;
import '../../../doctor_onboarding/presentation/screens/set_availability_screen.dart'
    show availabilitySummaryText;
import '../../../profile/presentation/widgets/profile_kit.dart';
import '../../../profile/presentation/widgets/profile_section.dart';
import '../../../recordings/presentation/widgets/recordings_section.dart';
import '../controllers/doctor_profile_controller.dart';
import '../widgets/doctor_identity_card.dart';

/// The doctor's profile as a standalone route.
///
/// The doctor shell hosts [DoctorProfileView] directly instead, so the nav bar
/// stays put when Profile is selected as a tab.
class DoctorProfileScreen extends StatelessWidget {
  const DoctorProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final barStyle = AppColors.overlayOnCanvas.copyWith(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: AppColors.canvas,
      systemNavigationBarIconBrightness: AppColors.navIconBrightness,
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: barStyle,
      child: ResponsivePage(
        backgroundColor: AppColors.canvas,
        scrollable: false,
        // The aurora header reaches the top of the display.
        underStatusBar: true,
        child: StatusBarArea(
          underHeader: true,
          style: barStyle,
          child: const DoctorProfileView(),
        ),
      ),
    );
  }
}

/// Profile: who the doctor is, then everything about their practice they can
/// change — availability first, because it is the one they change weekly.
///
/// This screen used to be the availability form itself: tapping Profile in the
/// nav bar opened Set Availability, and there was nowhere to see the doctor's
/// own details at all. Availability is one setting among several, so it is a
/// row here and a screen of its own behind it.
///
/// Carries no page shell of its own so it can sit inside one that already
/// exists — nesting `ResponsivePage` would double the Scaffold and SafeArea.
class DoctorProfileView extends StatefulWidget {
  const DoctorProfileView({super.key});

  @override
  State<DoctorProfileView> createState() => _DoctorProfileViewState();
}

class _DoctorProfileViewState extends State<DoctorProfileView> {
  late final DoctorProfileController _controller =
      sl<DoctorProfileController>();

  @override
  void initState() {
    super.initState();
    _controller.load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Opens a route and reloads if it reported a change.
  ///
  /// The fee screen and the edit form both write fields this screen renders, so
  /// coming back from either without re-reading would leave a stale summary
  /// under the row that had just been changed.
  Future<void> _openAndReload(String route) async {
    await Navigator.of(context).pushNamed(route);
    if (mounted) await _controller.load();
  }

  Future<void> _openAvailability() async {
    final saved = await Navigator.of(
      context,
    ).pushNamed<DoctorAvailability>(AppRoutes.doctorAvailability);

    // The screen hands back what it stored, so the summary under the row is
    // right the moment the doctor lands back here — no second round trip to
    // read what this app just wrote.
    if (saved != null && mounted) _controller.applyAvailability(saved);
  }

  /// Camera or gallery, then upload. A third option removes the photo, and
  /// only when there is one to remove.
  Future<void> _changePhoto() async {
    final sizing = context.sizing;
    final hasPhoto = _controller.dashboard?.photoUrl != null;

    final choice = await showModalBottomSheet<_PhotoChoice>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(sizing.radiusXl),
        ),
      ),
      builder: (context) => _PhotoSheet(canRemove: hasPhoto),
    );

    if (choice == null) return;

    switch (choice) {
      case _PhotoChoice.camera:
        await _controller.changePhoto(PhotoSource.camera);
      case _PhotoChoice.gallery:
        await _controller.changePhoto(PhotoSource.gallery);
      case _PhotoChoice.remove:
        await _controller.removePhoto();
    }
  }

  Future<void> _confirmLogout() async {
    final shouldLogOut = await AppConfirmDialog.show(
      context,
      title: 'Log out?',
      message:
          'You will be taken offline and patients will not be able to '
          'reach you until you sign back in.',
      confirmLabel: 'Log out',
      cancelLabel: 'Stay signed in',
      icon: Icons.logout_rounded,
      tone: AppConfirmTone.destructive,
    );

    if (!shouldLogOut || !mounted) return;

    final signedOut = await _controller.signOut();
    if (!signedOut || !mounted) return;

    // The whole stack goes: nothing behind this screen should survive a doctor
    // signing out.
    await Navigator.of(
      context,
    ).pushNamedAndRemoveUntil(AppRoutes.landing, (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        // No top bar. The hero header names the screen by showing whose it is,
        // and a bar reading "Profile" above a photo of you is a caption on a
        // caption — the room it took is the gradient's now.
        return _Body(
          controller: _controller,
          onOpen: _openAndReload,
          onOpenAvailability: _openAvailability,
          onChangePhoto: _changePhoto,
          onLogout: _confirmLogout,
        );
      },
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({
    required this.controller,
    required this.onOpen,
    required this.onOpenAvailability,
    required this.onChangePhoto,
    required this.onLogout,
  });

  final DoctorProfileController controller;

  /// Pushes a named route and reloads on the way back.
  final ValueChanged<String> onOpen;

  final VoidCallback onOpenAvailability;
  final VoidCallback onChangePhoto;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;

    if (controller.isInitialLoad) {
      return const Center(child: CircularProgressIndicator());
    }

    final dashboard = controller.dashboard;
    if (dashboard == null) {
      return _ProfileError(
        message: controller.errorMessage ?? 'Your profile is not available.',
        onRetry: controller.load,
      );
    }

    final practice = controller.practice;
    final stats = dashboard.stats;

    void open(String route) => onOpen(route);

    return AppRefreshIndicator(
      onRefresh: controller.load,
      // No horizontal padding on the list itself: the aurora band bleeds to
      // both edges, and everything below it is inset by the Padding further
      // down.
      child: ListView(
        padding: EdgeInsets.only(
          // Clear of the glass nav bar the list scrolls under.
          bottom: sizing.spacingXxl + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          ProfileAuroraHeader(
            title: 'My profile',
            onSettings: () => open(AppRoutes.doctorSettings),
            card: DoctorIdentityCard(
              dashboard: dashboard,
              onEdit: () => open(AppRoutes.doctorEditProfile),
              onChangePhoto: onChangePhoto,
              isSavingPhoto: controller.isSavingPhoto,
            ),
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: sizing.screenPaddingH),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(height: sizing.spacingMd),
                // An update the doctor put off on the sheet waits here.
                // Carries its own gap below, so none when it is absent.
                const AppUpdateCard(),
                // The four things a doctor comes to the profile for, as tiles:
                // the week's hours first, because they change weekly.
                ProfileTileRow(
                  left: ProfileQuickTile(
                    icon: Icons.event_available_rounded,
                    tint: AppColors.primaryVivid,
                    label: tr('Set Availability'),
                    // Empty until the schedule has been read: better than
                    // telling a doctor with a full week they have nothing set.
                    subtitle: switch (controller.availability) {
                      final availability? => availabilitySummaryText(
                        availability,
                      ),
                      null => tr('Your weekly hours'),
                    },
                    onTap: onOpenAvailability,
                  ),
                  right: ProfileQuickTile(
                    icon: Icons.trending_up_rounded,
                    tint: AppColors.success,
                    label: tr('Earnings'),
                    subtitle: tr('{amount} today', {
                      'amount': stats.earningsLabel,
                    }),
                    onTap: () => open(AppRoutes.doctorEarnings),
                  ),
                ),
                SizedBox(height: sizing.spacingSm),
                ProfileTileRow(
                  // Recordings patients made of their consultations with this
                  // doctor, by patient.
                  left: RecordingsEntry(
                    builder: (context, summary, openRecordings) =>
                        ProfileQuickTile(
                          icon: Icons.video_library_rounded,
                          tint: const Color(0xFFF59E0B),
                          label: tr('Call recordings'),
                          subtitle: summary,
                          onTap: openRecordings,
                        ),
                  ),
                  right: ProfileQuickTile(
                    icon: Icons.support_agent_rounded,
                    tint: const Color(0xFF6366F1),
                    label: tr('Help & support'),
                    subtitle: tr('Email our team'),
                    onTap: () => open(AppRoutes.contactSupport),
                  ),
                ),
                SizedBox(height: sizing.spacingXl),
                ProfileSection(
                  title: 'Practice',
                  child: ProfileCard(
                    padded: false,
                    children: [
                      ProfileActionRow(
                        icon: Icons.payments_rounded,
                        label: 'Consultation Fees',
                        // A subtitle, not a `value`: two prices do not fit
                        // beside a label and a chevron.
                        subtitle: switch (practice) {
                          final practice? => feeSummaryText(practice),
                          null => null,
                        },
                        // The practice-setup screen, which is where the fee is
                        // chosen. It is reachable after approval as well as
                        // during it, which is why `PATCH /doctors/me/fee`
                        // creates the record rather than answering 404.
                        onTap: () => open(AppRoutes.doctorPracticeSetup),
                      ),
                      ProfileActionRow(
                        icon: Icons.groups_rounded,
                        label: 'My Patients',
                        onTap: () => open(AppRoutes.doctorPatients),
                      ),
                      ProfileActionRow(
                        icon: Icons.receipt_long_rounded,
                        label: 'Consultation History',
                        onTap: () => open(AppRoutes.doctorAppointments),
                      ),
                      ProfileActionRow(
                        icon: Icons.rate_review_rounded,
                        label: 'Patient Reviews',
                        subtitle: 'What patients wrote after a consultation',
                        onTap: () => open(AppRoutes.doctorReviews),
                        showDivider: false,
                      ),
                    ],
                  ),
                ),
                SizedBox(height: sizing.spacingXl),
                ProfileSection(
                  title: 'Account',
                  child: ProfileCard(
                    padded: false,
                    children: [
                      ProfileActionRow(
                        icon: Icons.account_balance_rounded,
                        label: 'Bank & Payouts',
                        onTap: () => open(AppRoutes.doctorBankAccount),
                      ),
                      ProfileActionRow(
                        icon: Icons.workspace_premium_rounded,
                        label: 'Credentials & Documents',
                        onTap: () => open(AppRoutes.doctorCredentials),
                      ),
                      ProfileActionRow(
                        icon: Icons.tune_rounded,
                        label: 'Settings',
                        subtitle: 'Alerts, language & appearance',
                        onTap: () => open(AppRoutes.doctorSettings),
                        showDivider: false,
                      ),
                    ],
                  ),
                ),
                SizedBox(height: sizing.spacingXl),
                // The notice, the policies, the terms and a way out — the
                // same as on the patient's profile.
                ProfileSection(
                  title: 'Help & Legal',
                  child: ProfileCard(
                    padded: false,
                    children: [
                      ProfileActionRow(
                        icon: Icons.shield_outlined,
                        label: 'Data Protection',
                        subtitle: 'What we collect, and your rights (DPDP)',
                        onTap: () => open(AppRoutes.dataProtection),
                      ),
                      ProfileActionRow(
                        icon: Icons.lock_outline_rounded,
                        label: 'Privacy Policy',
                        onTap: () => open(AppRoutes.privacyPolicy),
                      ),
                      ProfileActionRow(
                        icon: Icons.description_outlined,
                        label: 'Terms & Conditions',
                        onTap: () => open(AppRoutes.termsAndConditions),
                      ),
                      ProfileActionRow(
                        icon: Icons.delete_outline_rounded,
                        label: 'Delete Account',
                        subtitle: 'Email us to close your account',
                        destructive: true,
                        onTap: () => open(AppRoutes.deleteAccount),
                        showDivider: false,
                      ),
                    ],
                  ),
                ),
                SizedBox(height: sizing.spacingXl),
                ProfileLogoutButton(
                  isBusy: controller.isSigningOut,
                  onPressed: onLogout,
                ),
                SizedBox(height: sizing.spacingMd),
                const AppVersionLabel(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// What the photo sheet offers.
enum _PhotoChoice { camera, gallery, remove }

class _PhotoSheet extends StatelessWidget {
  const _PhotoSheet({required this.canRemove});

  /// False when there is no photo to take away, so the destructive option is
  /// absent rather than present and inert.
  final bool canRemove;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: sizing.spacingSm),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_rounded),
              title: Text(tr('Take a photo'), style: sizing.text.fieldValue),
              onTap: () => Navigator.of(context).pop(_PhotoChoice.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_rounded),
              title: Text(
                tr('Choose from gallery'),
                style: sizing.text.fieldValue,
              ),
              onTap: () => Navigator.of(context).pop(_PhotoChoice.gallery),
            ),
            if (canRemove)
              ListTile(
                leading: Icon(
                  Icons.delete_outline_rounded,
                  color: AppColors.danger,
                ),
                title: Text(
                  tr('Remove photo'),
                  style: sizing.text.fieldValue.copyWith(
                    color: AppColors.danger,
                  ),
                ),
                onTap: () => Navigator.of(context).pop(_PhotoChoice.remove),
              ),
          ],
        ),
      ),
    );
  }
}

class _ProfileError extends StatelessWidget {
  const _ProfileError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;

    return Center(
      child: Padding(
        padding: sizing.screenPadding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.cloud_off_rounded,
              size: sizing.r(40),
              color: AppColors.textTertiary,
            ),
            SizedBox(height: sizing.spacingSm),
            Text(
              tr(message),
              style: sizing.text.bodySmall,
              textAlign: TextAlign.center,
            ),
            SizedBox(height: sizing.spacingXs),
            TextButton(
              onPressed: onRetry,
              child: Text(tr('Retry'), style: sizing.text.sectionAction),
            ),
          ],
        ),
      ),
    );
  }
}
