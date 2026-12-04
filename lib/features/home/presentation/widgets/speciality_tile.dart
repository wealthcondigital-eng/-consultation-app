import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../core/responsive/app_sizing.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../doctors/domain/entities/speciality.dart';
import '../../../../core/l10n/tr.dart';

/// A speciality's picture — a heart for cardiology, a tooth for dentistry —
/// so a patient finds theirs by looking rather than reading.
///
/// Drawn from `assets/specialities/`: one SVG per [SpecialitySymbol], each on
/// its own soft colour, so they stay sharp at any size and need no network.
/// An unknown speciality gets the neutral medical one.
class SpecialityArt extends StatelessWidget {
  const SpecialityArt({
    super.key,
    required this.symbol,
    required this.size,
    this.semanticLabel,
  });

  final SpecialitySymbol symbol;
  final double size;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return SvgPicture.asset(
      'assets/specialities/${symbol.assetName}.svg',
      width: size,
      height: size,
      semanticsLabel: semanticLabel,
    );
  }
}

/// What a speciality is for, in the words a patient would use — "Skin, hair,
/// acne" rather than "Dermatology" — so they can pick one without knowing the
/// medical name.
///
/// Keyed on the name first, for the specialities whose picture is shared
/// (Internal Medicine and General both draw the stethoscope), then on the
/// picture.
String specialityHint(Speciality speciality) {
  final name = speciality.name.toLowerCase();
  if (name.contains('internal')) return 'Fever, BP, sugar & thyroid';

  return switch (speciality.symbol) {
    SpecialitySymbol.general => 'Fever, cold, infections & check-ups',
    SpecialitySymbol.dentistry => 'Toothache, gums & braces',
    SpecialitySymbol.cardiology => 'Heart, BP & chest pain',
    SpecialitySymbol.paediatrics => 'Babies & children',
    SpecialitySymbol.dermatology => 'Skin, hair & acne',
    SpecialitySymbol.neurology => 'Headache, nerves & fits',
    SpecialitySymbol.mentalHealth => 'Stress, anxiety & sleep',
    SpecialitySymbol.orthopaedics => 'Bones, joints & back pain',
    SpecialitySymbol.ophthalmology => 'Eyes & vision',
    SpecialitySymbol.ent => 'Ear, nose & throat',
    SpecialitySymbol.pulmonology => 'Cough, asthma & breathing',
    SpecialitySymbol.gastro => 'Stomach, gut & liver',
    SpecialitySymbol.gynaecology => "Women's health & pregnancy",
    SpecialitySymbol.kidney => 'Kidney & urine problems',
    SpecialitySymbol.diabetes => 'Diabetes, thyroid & hormones',
    SpecialitySymbol.other => 'Specialist care',
  };
}

/// One speciality as a card: its picture, its full name, and a line on what
/// it treats, so a patient who does not know "Dermatology" still finds the
/// skin doctor.
///
/// Sized by its parent; the home screen lays two to a row.
class SpecialityTile extends StatelessWidget {
  const SpecialityTile({
    super.key,
    required this.speciality,
    required this.onTap,
  });

  final Speciality speciality;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    final radius = BorderRadius.circular(sizing.radiusLg);
    final name = tr(speciality.name);
    final hint = tr(specialityHint(speciality));

    return Semantics(
      button: true,
      label: '$name. $hint',
      excludeSemantics: true,
      child: Material(
        color: AppColors.surface,
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Container(
            padding: EdgeInsets.all(sizing.spacingMd - sizing.r(2)),
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(
                width: sizing.hairline,
                color: AppColors.border,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SpecialityArt(
                      symbol: speciality.symbol,
                      size: sizing.r(44),
                    ),
                    const Spacer(),
                    // The way in, so the card reads as something to tap.
                    Container(
                      width: sizing.r(26),
                      height: sizing.r(26),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(
                          alpha: AppColors.isDark ? 0.22 : 0.10,
                        ),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.arrow_forward_rounded,
                        size: sizing.iconXs,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: sizing.spacingSm),
                // The full name, wrapping rather than cut: "Stress Manageme…"
                // told nobody anything.
                Text(
                  name,
                  style: sizing.text.cardTitle.copyWith(
                    fontWeight: FontWeight.w800,
                    height: 1.2,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                SizedBox(height: sizing.r(3)),
                Text(
                  hint,
                  style: sizing.text.metaLabel.copyWith(
                    color: AppColors.textSecondary,
                    height: 1.3,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
