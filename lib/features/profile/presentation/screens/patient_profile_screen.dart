import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/l10n/tr.dart';
import '../../../../core/media/profile_photo_picker.dart';
import '../../../../core/responsive/app_sizing.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_shadows.dart';
import '../../../../core/widgets/app_confirm_dialog.dart';
import '../../../../core/update/app_update_prompt.dart';
import '../../../../core/widgets/app_refresh_indicator.dart';
import '../../../../core/widgets/app_snackbar.dart';
import '../../../../core/widgets/app_status_view.dart';
import '../../../../core/widgets/remote_avatar.dart';
import '../../../home/domain/entities/patient_dashboard.dart';
import '../../../home/presentation/widgets/aurora_header.dart';
import '../../../../core/widgets/app_version_label.dart';
import '../../../../core/widgets/responsive_page.dart';
import '../../domain/entities/medical_history.dart';
import '../../domain/entities/patient_account.dart';
import '../controllers/patient_profile_controller.dart';
import '../widgets/medical_history_card.dart';
import '../widgets/patient_stats_card.dart';
import '../widgets/profile_section.dart';
import '../../../recordings/presentation/widgets/recordings_section.dart';

/// My Profile as a standalone route: the view inside the shared page shell.
///
/// The patient shell hosts [PatientProfileView] directly instead, so the nav
/// bar stays put when Profile is selected as a tab.
class PatientProfileScreen extends StatelessWidget {
  const PatientProfileScreen({super.key});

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
        child: PatientProfileView(),
      ),
    );
  }
}

/// My Profile: who the patient is, what their record says, and the account
/// controls.
///
/// Carries no page shell of its own so it can sit inside one that already
/// exists — nesting `ResponsivePage` would double the Scaffold and SafeArea.
class PatientProfileView extends StatefulWidget {
  const PatientProfileView({super.key});

  @override
  State<PatientProfileView> createState() => _PatientProfileViewState();
}

class _PatientProfileViewState extends State<PatientProfileView> {
  late final PatientProfileController _controller =
      sl<PatientProfileController>();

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

  /// Surfaces a photo change that failed. The avatar has already reverted by
  /// the time this runs.
  void _onChanged() {
    final message = _controller.errorMessage;
    if (message == null || !mounted) return;

    // Only while there is an account to show. Before the first load, the
    // message belongs on the error view rather than in a snackbar over a
    // spinner.
    if (_controller.account == null) return;

    _controller.acknowledgeError();
    AppSnackBar.error(context, message);
  }

  Future<void> _editDetails(PatientAccount account) async {
    final saved = await Navigator.of(
      context,
    ).pushNamed<Object>(AppRoutes.editProfile, arguments: account);

    if (!mounted) return;

    switch (saved) {
      // The record the server answered the save with — the backend's own word
      // on what it stored, so it goes on screen as is.
      case final PatientAccount stored:
        await _controller.applySavedAccount(stored);
      // Saved, but no record came back: read it.
      case true:
        await _controller.load();
    }
  }

  /// Opens the medical-history form and folds back what it stored.
  ///
  /// The screen hands the record over, so the summary card is right the moment
  /// the patient lands back here — no second round trip to read what this app
  /// just wrote.
  Future<void> _editMedicalHistory() async {
    final saved = await Navigator.of(
      context,
    ).pushNamed<MedicalHistory>(AppRoutes.medicalHistory);

    if (saved != null && mounted) await _controller.load();
  }

  /// Camera or gallery, then upload. A third option removes the photo, and only
  /// when there is one to remove.
  Future<void> _changePhoto() async {
    final account = _controller.account;
    if (account == null) return;

    final sizing = context.sizing;

    final choice = await showModalBottomSheet<_PhotoChoice>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(sizing.radiusXl),
        ),
      ),
      builder: (context) => _PhotoSheet(canRemove: account.avatarUrl != null),
    );

    if (choice == null || !mounted) return;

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
    final navigator = Navigator.of(context);

    final shouldLogOut = await AppConfirmDialog.show(
      context,
      title: 'Log out?',
      message:
          'You will need your phone number and a new code to sign back '
          'in. Your consultations and medical record stay on your account.',
      confirmLabel: 'Log out',
      cancelLabel: 'Stay signed in',
      icon: Icons.logout_rounded,
      tone: AppConfirmTone.destructive,
    );

    if (!shouldLogOut) return;

    final signedOut = await _controller.signOut();
    if (!signedOut) return;

    // The whole stack goes: nothing behind this screen should survive a
    // patient signing out. The navigator was captured before the awaits, so no
    // `BuildContext` is read across them.
    await navigator.pushNamedAndRemoveUntil(
      AppRoutes.landing,
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        // No top bar. The hero header names the screen by showing whose it is,
        // and a bar reading "My Profile" above a photo of you is a caption on a
        // caption — the room it took is the gradient's now.
        return _Body(
          controller: _controller,
          onLogout: _confirmLogout,
          onEditDetails: _editDetails,
          onEditMedicalHistory: _editMedicalHistory,
          onChangePhoto: _changePhoto,
        );
      },
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({
    required this.controller,
    required this.onLogout,
    required this.onEditDetails,
    required this.onEditMedicalHistory,
    required this.onChangePhoto,
  });

  final PatientProfileController controller;
  final VoidCallback onLogout;
  final ValueChanged<PatientAccount> onEditDetails;
  final VoidCallback onEditMedicalHistory;
  final VoidCallback onChangePhoto;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;

    if (controller.isInitialLoad) {
      return const Center(child: CircularProgressIndicator());
    }

    final account = controller.account;
    if (account == null) {
      return AppErrorView(
        message: controller.errorMessage ?? 'Your profile is not available.',
        onRetry: controller.load,
      );
    }

    void open(String route) => Navigator.of(context).pushNamed(route);

    return AppRefreshIndicator(
      onRefresh: controller.load,
      child: ListView(
        padding: EdgeInsets.only(
          // Clear of the glass nav bar the list scrolls under.
          bottom: sizing.spacingXxl + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          _ProfileHeader(
            account: account,
            dashboard: controller.dashboard,
            isSavingPhoto: controller.isSavingPhoto,
            onChangePhoto: onChangePhoto,
            onEdit: () => onEditDetails(account),
            onSettings: () => open(AppRoutes.patientSettings),
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: sizing.screenPaddingH),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(height: sizing.spacingMd),
                // An update the patient put off on the sheet waits here.
                // Carries its own gap below, so none when it is absent.
                const AppUpdateCard(),
                // The four places people come to the profile for, as tiles
                // rather than rows: one tap, and readable at a glance.
                _QuickActions(
                  onAppointments: () => open(AppRoutes.patientAppointments),
                  onSettings: () => open(AppRoutes.patientSettings),
                  onHelp: () => open(AppRoutes.contactSupport),
                ),
                SizedBox(height: sizing.spacingXl),
                ProfileSection(
                  title: 'Medical History',
                  actionLabel: 'Open',
                  onAction: onEditMedicalHistory,
                  child: MedicalHistoryCard(
                    // The empty record rather than hiding the card. A patient
                    // with no history recorded is exactly who this card should
                    // be asking.
                    history:
                        account.medicalHistory ?? const MedicalHistory.empty(),
                    onEdit: onEditMedicalHistory,
                  ),
                ),
                SizedBox(height: sizing.spacingXl),
                ProfileSection(
                  title: 'Personal Details',
                  actionLabel: 'Edit',
                  onAction: () => onEditDetails(account),
                  child: _PersonalDetails(account: account),
                ),
                SizedBox(height: sizing.spacingXl),
                // Everything Play and the DPDP Act ask to be reachable from
                // inside the app: the notice, the policies, the terms and a
                // way out. Contact is the Help tile above.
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
                        icon: Icons.currency_rupee_rounded,
                        label: 'Cancellation & Refund Policy',
                        onTap: () => open(AppRoutes.cancellationAndRefund),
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
                _LogoutButton(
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

/// The top of the profile: a short aurora band with the screen's name and the
/// settings gear, and an identity card lifted half onto it — photo, name,
/// contact, age and blood group, an edit button, and the three figures.
class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({
    required this.account,
    required this.dashboard,
    required this.isSavingPhoto,
    required this.onChangePhoto,
    required this.onEdit,
    required this.onSettings,
  });

  final PatientAccount account;
  final PatientDashboard? dashboard;
  final bool isSavingPhoto;
  final VoidCallback onChangePhoto;
  final VoidCallback onEdit;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;

    return Stack(
      children: [
        // The band is behind the top half of the card, so its height is
        // fixed and the card decides the header's height.
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: sizing.r(150),
          child: AuroraBackdrop(
            waveDepth: sizing.r(26),
            child: const SizedBox.expand(),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            sizing.screenPaddingH,
            sizing.spacingSm,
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
                      tr('My profile'),
                      style: sizing.text.headline.copyWith(
                        color: AppColors.onBrand,
                        fontSize: sizing.sp(22),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  _FrostedIconButton(
                    icon: Icons.settings_rounded,
                    tooltip: tr('Settings'),
                    onTap: onSettings,
                  ),
                ],
              ),
              SizedBox(height: sizing.spacingMd),
              _IdentityCard(
                account: account,
                dashboard: dashboard,
                isSavingPhoto: isSavingPhoto,
                onChangePhoto: onChangePhoto,
                onEdit: onEdit,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _IdentityCard extends StatelessWidget {
  const _IdentityCard({
    required this.account,
    required this.dashboard,
    required this.isSavingPhoto,
    required this.onChangePhoto,
    required this.onEdit,
  });

  final PatientAccount account;
  final PatientDashboard? dashboard;
  final bool isSavingPhoto;
  final VoidCallback onChangePhoto;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    final name = account.fullName.trim();
    final age = account.ageAt(DateTime.now());
    final blood = account.bloodGroup;
    final dashboard = this.dashboard;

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
                  account: account,
                  isSaving: isSavingPhoto,
                  onChange: onChangePhoto,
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
                      SizedBox(height: sizing.r(2)),
                      Text(
                        // The phone number when there is no email: the
                        // number is the account's identity.
                        account.email.isEmpty
                            ? account.phoneNumber
                            : account.email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: sizing.text.metaLabel.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      if (age != null || blood != null) ...[
                        SizedBox(height: sizing.spacingXs),
                        Wrap(
                          spacing: sizing.spacingXs,
                          runSpacing: sizing.spacingXxs,
                          children: [
                            if (blood != null)
                              _Chip(
                                icon: Icons.bloodtype_rounded,
                                label: blood.shortLabel,
                                tint: AppColors.danger,
                              ),
                            if (age != null)
                              _Chip(
                                icon: Icons.cake_rounded,
                                label: tr('{n} yrs', {'n': age}),
                                tint: AppColors.primaryVivid,
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                SizedBox(width: sizing.spacingXs),
                Tooltip(
                  message: tr('Edit profile'),
                  child: Material(
                    color: AppColors.primarySurface,
                    shape: const CircleBorder(),
                    child: InkWell(
                      onTap: onEdit,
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
                ),
              ],
            ),
          ),
          // The figures could not be read: the profile is perfectly usable
          // without them, so they are simply absent.
          if (dashboard != null) ...[
            Divider(
              height: sizing.hairline,
              thickness: sizing.hairline,
              color: AppColors.dividerFaint,
            ),
            PatientStatsCard(
              dashboard: dashboard,
              bare: true,
              onCompleteProfile: onEdit,
            ),
          ],
        ],
      ),
    );
  }
}

/// The photo, with the camera badge that changes it.
class _Photo extends StatelessWidget {
  const _Photo({
    required this.account,
    required this.isSaving,
    required this.onChange,
  });

  final PatientAccount account;
  final bool isSaving;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    final size = sizing.r(72);

    return SizedBox.square(
      dimension: size,
      child: Stack(
        clipBehavior: Clip.none,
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
              path: account.avatarUrl,
              initials: account.initials,
              size: size,
              semanticLabel: tr('{name} profile photo', {
                'name': account.fullName,
              }),
            ),
          ),
          if (isSaving)
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.35),
                  shape: BoxShape.circle,
                ),
                child: const Center(
                  child: CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation(Colors.white),
                  ),
                ),
              ),
            ),
          Positioned(
            right: -sizing.r(4),
            bottom: -sizing.r(2),
            child: Semantics(
              button: true,
              label: tr('Change profile photo'),
              child: Material(
                color: AppColors.primary,
                shape: CircleBorder(
                  side: BorderSide(
                    color: AppColors.surface,
                    width: sizing.r(2),
                  ),
                ),
                child: InkWell(
                  onTap: isSaving ? null : onChange,
                  customBorder: const CircleBorder(),
                  child: SizedBox.square(
                    dimension: sizing.r(28),
                    child: Icon(
                      Icons.photo_camera_rounded,
                      size: sizing.iconXs,
                      color: AppColors.onBrand,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.label, required this.tint});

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

/// Appointments, recordings, settings and help, two by two.
class _QuickActions extends StatelessWidget {
  const _QuickActions({
    required this.onAppointments,
    required this.onSettings,
    required this.onHelp,
  });

  final VoidCallback onAppointments;
  final VoidCallback onSettings;
  final VoidCallback onHelp;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    final gap = SizedBox.square(dimension: sizing.spacingSm);

    return Column(
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _QuickTile(
                  icon: Icons.calendar_month_rounded,
                  tint: AppColors.primaryVivid,
                  label: tr('My Appointments'),
                  subtitle: tr('Upcoming and past'),
                  onTap: onAppointments,
                ),
              ),
              gap,
              Expanded(
                child: RecordingsEntry(
                  builder: (context, summary, open) => _QuickTile(
                    icon: Icons.video_library_rounded,
                    tint: const Color(0xFFF59E0B),
                    label: tr('Call recordings'),
                    subtitle: summary,
                    onTap: open,
                  ),
                ),
              ),
            ],
          ),
        ),
        gap,
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _QuickTile(
                  icon: Icons.tune_rounded,
                  tint: const Color(0xFF6366F1),
                  label: tr('Settings'),
                  subtitle: tr('Alerts & language'),
                  onTap: onSettings,
                ),
              ),
              gap,
              Expanded(
                child: _QuickTile(
                  icon: Icons.support_agent_rounded,
                  tint: AppColors.success,
                  label: tr('Help & support'),
                  subtitle: tr('Email our team'),
                  onTap: onHelp,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _QuickTile extends StatelessWidget {
  const _QuickTile({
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

/// Contact on top, full width — an email does not fit half a row — then date
/// of birth, gender and blood group side by side.
class _PersonalDetails extends StatelessWidget {
  const _PersonalDetails({required this.account});

  final PatientAccount account;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    final gender = account.gender;
    final blood = account.bloodGroup;

    return Container(
      padding: EdgeInsets.all(sizing.spacingSm),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(sizing.radiusLg),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ContactLine(
            icon: Icons.mail_rounded,
            label: tr('Email'),
            value: account.email.isEmpty ? '—' : account.email,
          ),
          _ContactLine(
            icon: Icons.phone_rounded,
            label: tr('Phone Number'),
            value: account.phoneNumber,
          ),
          SizedBox(height: sizing.spacingXs),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _FactTile(
                    icon: Icons.cake_rounded,
                    label: tr('Date of Birth'),
                    value: account.dateOfBirthLabel,
                  ),
                ),
                SizedBox(width: sizing.spacingXs),
                Expanded(
                  child: _FactTile(
                    icon: Icons.wc_rounded,
                    label: tr('Gender'),
                    value: gender == null ? '—' : tr(gender.label),
                  ),
                ),
                SizedBox(width: sizing.spacingXs),
                Expanded(
                  child: _FactTile(
                    icon: Icons.bloodtype_rounded,
                    label: tr('Blood Group'),
                    value: blood == null ? '—' : tr(blood.label),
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

class _ContactLine extends StatelessWidget {
  const _ContactLine({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;

    return Padding(
      padding: EdgeInsets.all(sizing.spacingXs),
      child: Row(
        children: [
          Container(
            width: sizing.r(38),
            height: sizing.r(38),
            decoration: BoxDecoration(
              color: AppColors.primarySurface,
              borderRadius: BorderRadius.circular(sizing.radiusMd),
            ),
            child: Icon(
              icon,
              size: sizing.iconSm,
              color: AppColors.primaryVivid,
            ),
          ),
          SizedBox(width: sizing.spacingSm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: sizing.text.metaLabel.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: sizing.text.fieldValue.copyWith(
                    fontWeight: FontWeight.w700,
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

class _FactTile extends StatelessWidget {
  const _FactTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: sizing.spacingXs,
        vertical: sizing.spacingSm,
      ),
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(sizing.radiusMd),
      ),
      child: Column(
        children: [
          Icon(icon, size: sizing.iconSm, color: AppColors.primaryVivid),
          SizedBox(height: sizing.spacingXxs),
          Text(
            value,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: sizing.text.metaLabel.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(height: sizing.r(2)),
          Text(
            label,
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

/// Soft red rather than an outline: clearly the way out, without shouting
/// louder than everything above it.
class _LogoutButton extends StatelessWidget {
  const _LogoutButton({required this.isBusy, required this.onPressed});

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

class _FrostedIconButton extends StatelessWidget {
  const _FrostedIconButton({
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
