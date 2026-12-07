import 'package:flutter/material.dart';

import '../../../../core/format/app_date_format.dart';
import '../../../../core/l10n/tr.dart';
import '../../../../core/responsive/app_sizing.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_shadows.dart';
import '../../../../core/widgets/remote_avatar.dart';
import '../../../appointments/domain/entities/appointment.dart';
import '../../../consultation/domain/entities/consultation_mode.dart';

/// The patient's most recent consultation on the dashboard: who it was with,
/// how it went, the three facts people look for — when, how long, what it
/// cost — and what they can do next, as buttons rather than links.
///
/// The history list keeps the denser `AppointmentCard`; this one is built for
/// the one consultation the home screen shows, where the next step matters
/// more than the record.
class LastConsultationCard extends StatelessWidget {
  const LastConsultationCard({
    super.key,
    required this.appointment,
    required this.onViewReceipt,
    this.onRejoin,
    this.onConsultAgain,
    this.onOpenChat,
  });

  final Appointment appointment;
  final VoidCallback onViewReceipt;

  /// Null while a join is already under way. Shown only while the call can
  /// still be joined.
  final VoidCallback? onRejoin;

  /// Opens the doctor again. Null hides it — an anonymous consultation has no
  /// doctor to go back to.
  final VoidCallback? onConsultAgain;

  /// The thread with the doctor, holding the call recordings.
  final VoidCallback? onOpenChat;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    final tone = _Tone.of(appointment.status);
    final radius = BorderRadius.circular(sizing.radiusLg);
    final rejoin = onRejoin;
    final canRejoin = appointment.isRejoinable;
    final consultAgain = appointment.isAnonymous ? null : onConsultAgain;
    final showBill = appointment.hasReceipt;
    final openChat =
        appointment.status == AppointmentStatus.completed &&
            !appointment.isAnonymous &&
            appointment.counterpartId != null
        ? onOpenChat
        : null;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: radius,
        border: Border.all(color: AppColors.border, width: sizing.hairline),
        boxShadow: AppShadows.card,
      ),
      padding: EdgeInsets.all(sizing.spacingMd),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              RemoteAvatar(
                path: null,
                initials: appointment.isAnonymous
                    ? '?'
                    : initialsOf(appointment.counterpartName),
                size: sizing.r(52),
                semanticLabel: appointment.counterpartName,
              ),
              SizedBox(width: sizing.spacingSm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      appointment.counterpartName,
                      style: sizing.text.cardTitle.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (appointment.counterpartSubtitle.isNotEmpty)
                      Text(
                        tr(appointment.counterpartSubtitle),
                        style: sizing.text.metaLabel.copyWith(
                          color: AppColors.textSecondary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
              SizedBox(width: sizing.spacingXs),
              _StatusPill(tone: tone),
            ],
          ),
          SizedBox(height: sizing.spacingMd),
          _Facts(appointment: appointment),
          if (appointment.concern case final concern?) ...[
            SizedBox(height: sizing.spacingSm),
            Text(
              '“$concern”',
              style: sizing.text.bodySmall.copyWith(
                color: AppColors.textSecondary,
                fontStyle: FontStyle.italic,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          SizedBox(height: sizing.spacingMd),
          if (canRejoin && rejoin != null)
            _ActionButton(
              icon: Icons.videocam_rounded,
              label: 'Rejoin',
              filled: true,
              onTap: rejoin,
            )
          else
            Row(
              children: [
                if (consultAgain != null)
                  Expanded(
                    child: _ActionButton(
                      icon: Icons.replay_rounded,
                      label: 'Consult again',
                      filled: true,
                      onTap: consultAgain,
                    ),
                  ),
                if (consultAgain != null && showBill)
                  SizedBox(width: sizing.spacingSm),
                if (showBill)
                  Expanded(
                    child: _ActionButton(
                      icon: Icons.receipt_long_rounded,
                      label: 'View bill',
                      filled: false,
                      onTap: onViewReceipt,
                    ),
                  ),
              ],
            ),
          if (openChat != null) ...[
            SizedBox(height: sizing.spacingXs),
            _ActionButton(
              icon: Icons.chat_bubble_outline_rounded,
              label: 'Chat & recordings',
              filled: false,
              quiet: true,
              onTap: openChat,
            ),
          ],
        ],
      ),
    );
  }
}

/// When, how long, what it cost: three tiles side by side.
class _Facts extends StatelessWidget {
  const _Facts({required this.appointment});

  final Appointment appointment;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    final at = appointment.occursAt;
    final isVideo = appointment.mode == ConsultationMode.video;

    final facts = [
      (
        Icons.calendar_today_rounded,
        AppDateFormat.dayMonth(at),
        AppDateFormat.clockTime(at),
      ),
      (
        isVideo ? Icons.videocam_rounded : Icons.call_rounded,
        tr(appointment.mode.shortLabel),
        appointment.durationSeconds > 0
            ? appointment.durationLabel
            : tr(appointment.status.label),
      ),
      (
        Icons.currency_rupee_rounded,
        appointment.totalLabel ?? '—',
        switch (appointment.rating) {
          final rating? => tr('Rated {stars}/5', {'stars': rating}),
          null => tr('Fee'),
        },
      ),
    ];

    return Container(
      padding: EdgeInsets.symmetric(vertical: sizing.spacingSm),
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(sizing.radiusMd),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            for (final (index, (icon, value, caption)) in facts.indexed) ...[
              if (index > 0)
                VerticalDivider(
                  width: sizing.hairline,
                  thickness: sizing.hairline,
                  color: AppColors.border,
                ),
              Expanded(
                child: Column(
                  children: [
                    Icon(icon, size: sizing.iconSm, color: AppColors.primary),
                    SizedBox(height: sizing.r(4)),
                    Text(
                      value,
                      style: sizing.text.cardTitle.copyWith(
                        fontSize: sizing.sp(14),
                        fontWeight: FontWeight.w800,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      caption,
                      style: sizing.text.metaLabel.copyWith(
                        color: AppColors.textSecondary,
                        fontSize: sizing.sp(11),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.tone});

  final _Tone tone;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: sizing.spacingXs + sizing.r(2),
        vertical: sizing.r(4),
      ),
      decoration: BoxDecoration(
        color: tone.accent.withValues(alpha: AppColors.isDark ? 0.18 : 0.10),
        borderRadius: BorderRadius.circular(sizing.radiusPill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(tone.icon, size: sizing.iconXs * 0.85, color: tone.accent),
          SizedBox(width: sizing.r(4)),
          Text(
            tr(tone.label),
            style: sizing.text.badgeLabel.copyWith(
              color: tone.accent,
              fontSize: sizing.sp(11),
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _Tone {
  const _Tone(this.label, this.icon, this.accent);

  final String label;
  final IconData icon;
  final Color accent;

  static _Tone of(AppointmentStatus status) => switch (status) {
    AppointmentStatus.completed => _Tone(
      'Completed',
      Icons.check_circle_rounded,
      AppColors.successStrong,
    ),
    AppointmentStatus.cancelled => _Tone(
      'Cancelled',
      Icons.cancel_rounded,
      AppColors.danger,
    ),
    AppointmentStatus.expired => _Tone(
      'Not connected',
      Icons.phone_missed_rounded,
      AppColors.warning,
    ),
    AppointmentStatus.inProgress => _Tone(
      'In progress',
      Icons.videocam_rounded,
      AppColors.primary,
    ),
    _ => _Tone(status.label, Icons.event_available_rounded, AppColors.primary),
  };
}

/// A compact button for a card: filled brand, outlined, or a quiet text row.
class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.icon,
    required this.label,
    required this.filled,
    required this.onTap,
    this.quiet = false,
  });

  final IconData icon;
  final String label;
  final bool filled;
  final bool quiet;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    final radius = BorderRadius.circular(sizing.radiusMd);
    final fg = filled ? AppColors.onBrand : AppColors.primary;

    return Material(
      color: quiet || !filled ? Colors.transparent : null,
      borderRadius: radius,
      child: Ink(
        decoration: BoxDecoration(
          gradient: filled ? AppColors.brandSweep : null,
          borderRadius: radius,
          border: filled || quiet
              ? null
              : Border.all(color: AppColors.primary.withValues(alpha: 0.45)),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: SizedBox(
            height: sizing.r(quiet ? 36 : 44),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: sizing.iconSm, color: fg),
                SizedBox(width: sizing.spacingXs),
                Flexible(
                  child: Text(
                    tr(label),
                    style: sizing.text.buttonLabelCompact.copyWith(
                      color: fg,
                      fontWeight: FontWeight.w700,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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

/// One doctor the patient has seen, in the "Consult again" row: who, what
/// kind of doctor, when they last spoke, and one clear button.
class RecentDoctorCard extends StatelessWidget {
  const RecentDoctorCard({
    super.key,
    required this.appointment,
    required this.onTap,
  });

  final Appointment appointment;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    final radius = BorderRadius.circular(sizing.radiusLg);
    final speciality = appointment.counterpartSubtitle.isEmpty
        ? tr('Doctor')
        : tr(appointment.counterpartSubtitle);

    return Semantics(
      button: true,
      label: tr('Consult {name} again', {'name': appointment.counterpartName}),
      excludeSemantics: true,
      child: Material(
        color: AppColors.surface,
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Container(
            padding: EdgeInsets.all(sizing.spacingSm + sizing.r(2)),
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
                  children: [
                    RemoteAvatar(
                      path: null,
                      initials: initialsOf(appointment.counterpartName),
                      size: sizing.r(44),
                      semanticLabel: appointment.counterpartName,
                    ),
                    SizedBox(width: sizing.spacingSm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            appointment.counterpartName,
                            style: sizing.text.cardTitle.copyWith(
                              fontSize: sizing.sp(14),
                              fontWeight: FontWeight.w800,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            speciality,
                            style: sizing.text.metaLabel.copyWith(
                              color: AppColors.textSecondary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                SizedBox(height: sizing.spacingSm),
                Row(
                  children: [
                    Icon(
                      Icons.history_rounded,
                      size: sizing.iconXs,
                      color: AppColors.textTertiary,
                    ),
                    SizedBox(width: sizing.r(4)),
                    Expanded(
                      child: Text(
                        tr('Last: {date}', {
                          'date': AppDateFormat.dayMonth(appointment.occursAt),
                        }),
                        style: sizing.text.metaLabel.copyWith(
                          color: AppColors.textTertiary,
                          fontSize: sizing.sp(11),
                        ),
                        maxLines: 1,
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                Container(
                  height: sizing.r(34),
                  decoration: BoxDecoration(
                    color: AppColors.primarySurface,
                    borderRadius: BorderRadius.circular(sizing.radiusPill),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.replay_rounded,
                        size: sizing.iconXs,
                        color: AppColors.primary,
                      ),
                      SizedBox(width: sizing.r(4)),
                      Text(
                        tr('Consult'),
                        style: sizing.text.metaLabel.copyWith(
                          color: AppColors.primaryDeep,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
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
