import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/branding/app_brand.dart';
import '../../../../core/l10n/tr.dart';
import '../../../../core/responsive/app_sizing.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_snackbar.dart';
import '../../../../core/widgets/app_top_bar.dart';
import '../../../../core/widgets/responsive_page.dart';
import '../../../legal/domain/entities/legal_document.dart';

/// How to close the account: by email to the support address.
///
/// The business's decision (2026-12-07): deletion is handled by a person, on
/// request, rather than by a button in the app. The screen says so plainly,
/// shows the address, and opens a ready-written email in one tap — with a copy
/// fallback for a phone with no mail app.
class DeleteAccountScreen extends StatelessWidget {
  const DeleteAccountScreen({super.key});

  static final Uri _mailto = Uri(
    scheme: 'mailto',
    path: SupportDetails.email,
    query: _encode({
      'subject': 'Account deletion request',
      'body':
          'Please delete my ${AppBrand.name} account and its data.\n\n'
          'Registered phone number: ',
    }),
  );

  /// `Uri(queryParameters:)` encodes spaces as `+`, which mail apps show
  /// literally. Percent-encoding keeps the subject readable.
  static String _encode(Map<String, String> params) => params.entries
      .map(
        (e) => '${Uri.encodeComponent(e.key)}=${Uri.encodeComponent(e.value)}',
      )
      .join('&');

  Future<void> _email(BuildContext context) async {
    var opened = false;
    try {
      opened = await launchUrl(_mailto);
    } catch (_) {}
    if (opened) return;

    // No mail app: the address on the clipboard is the next best thing.
    await Clipboard.setData(const ClipboardData(text: SupportDetails.email));
    if (context.mounted) {
      AppSnackBar.info(
        context,
        tr('Copied {value}', {'value': SupportDetails.email}),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;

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
              title: 'Delete Account',
              variant: AppTopBarVariant.outlined,
            ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  sizing.screenPaddingH,
                  sizing.spacingMd,
                  sizing.screenPaddingH,
                  sizing.spacingLg,
                ),
                children: [
                  const _Hero(),
                  SizedBox(height: sizing.spacingMd),
                  _AddressCard(onTap: () => _email(context)),
                  SizedBox(height: sizing.spacingMd),
                  const _WhatGoes(),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                sizing.screenPaddingH,
                sizing.spacingXs,
                sizing.screenPaddingH,
                sizing.spacingMd,
              ),
              child: AppButton.primary(
                label: 'Email us to delete',
                leading: const Icon(Icons.mail_outline_rounded),
                onPressed: () => _email(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The one thing the screen has to say.
class _Hero extends StatelessWidget {
  const _Hero();

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;

    return Container(
      padding: EdgeInsets.all(sizing.cardPadding),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(sizing.radiusLg),
        border: Border.all(color: AppColors.border, width: sizing.hairline),
      ),
      child: Column(
        children: [
          Container(
            width: sizing.r(64),
            height: sizing.r(64),
            decoration: BoxDecoration(
              color: AppColors.dangerSurface,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.person_remove_rounded,
              size: sizing.r(30),
              color: AppColors.danger,
            ),
          ),
          SizedBox(height: sizing.spacingMd),
          Text(
            tr('Want to delete your account?'),
            textAlign: TextAlign.center,
            style: sizing.text.cardTitleLarge.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          SizedBox(height: sizing.spacingXs),
          Text(
            tr(
              'Please contact {email} from your email. Mention your '
              'registered phone number and we will delete your account and '
              'its data.',
              {'email': SupportDetails.email},
            ),
            textAlign: TextAlign.center,
            style: sizing.text.bodySmall.copyWith(
              color: AppColors.textSecondary,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

/// The address itself, large enough to read out and tappable to write to.
class _AddressCard extends StatelessWidget {
  const _AddressCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    final radius = BorderRadius.circular(sizing.radiusLg);

    return Material(
      color: AppColors.primarySurface,
      borderRadius: radius,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Padding(
          padding: EdgeInsets.all(sizing.spacingMd),
          child: Row(
            children: [
              Container(
                width: sizing.r(40),
                height: sizing.r(40),
                decoration: BoxDecoration(
                  gradient: AppColors.brandSweep,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.alternate_email_rounded,
                  size: sizing.iconSm,
                  color: AppColors.onBrand,
                ),
              ),
              SizedBox(width: sizing.spacingSm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr('Email'),
                      style: sizing.text.metaLabel.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    Text(
                      SupportDetails.email,
                      style: sizing.text.cardTitle.copyWith(
                        color: AppColors.primaryDeep,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.open_in_new_rounded,
                size: sizing.iconSm,
                color: AppColors.primary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// What deletion erases, and a way to the notice for the rest.
class _WhatGoes extends StatelessWidget {
  const _WhatGoes();

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    const items = [
      (Icons.person_outline_rounded, 'Your profile and photo'),
      (Icons.folder_open_rounded, 'Your reports and medical history'),
      (Icons.badge_outlined, 'Your sign-in and account details'),
    ];

    return Container(
      padding: EdgeInsets.all(sizing.cardPadding),
      decoration: BoxDecoration(
        color: AppColors.dangerSurface,
        borderRadius: BorderRadius.circular(sizing.radiusLg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.warning_amber_rounded,
                size: sizing.iconSm,
                color: AppColors.danger,
              ),
              SizedBox(width: sizing.spacingXs),
              Expanded(
                child: Text(
                  tr('This cannot be undone'),
                  style: sizing.text.cardTitle,
                ),
              ),
            ],
          ),
          SizedBox(height: sizing.spacingSm),
          for (final (icon, label) in items)
            Padding(
              padding: EdgeInsets.only(bottom: sizing.spacingXs),
              child: Row(
                children: [
                  Icon(icon, size: sizing.iconSm, color: AppColors.danger),
                  SizedBox(width: sizing.spacingSm),
                  Expanded(
                    child: Text(tr(label), style: sizing.text.bodySmall),
                  ),
                ],
              ),
            ),
          SizedBox(height: sizing.spacingXs),
          GestureDetector(
            onTap: () =>
                Navigator.of(context).pushNamed(AppRoutes.dataProtection),
            child: Text(
              tr('What happens to your data'),
              style: sizing.text.bodySmall.copyWith(
                color: AppColors.danger,
                fontWeight: FontWeight.w600,
                decoration: TextDecoration.underline,
                decorationColor: AppColors.danger,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
