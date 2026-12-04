import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/format/app_date_format.dart';
import '../../../../core/responsive/app_sizing.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_refresh_indicator.dart';
import '../../../../core/widgets/app_status_view.dart';
import '../../../../core/widgets/app_top_bar.dart';
import '../../../../core/widgets/responsive_page.dart';
import '../../domain/entities/app_notification.dart';
import '../controllers/notifications_controller.dart';
import '../../../../core/l10n/tr.dart';

/// Everything the app has told this user, newest first.
///
/// A short summary, a filter between everything and only what is new, and the
/// messages grouped by day — each day one rounded card with a row per message,
/// the way a phone's own settings and inbox lists read. Every row carries its
/// kind twice over, as a coloured icon tile and a small label, so a booking and
/// a reminder can be told apart without reading either.
///
/// The list only shows messages. Tapping one marks it read and goes nowhere.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  late final NotificationsController _controller =
      sl<NotificationsController>();

  /// Only unread messages, when true.
  bool _unreadOnly = false;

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
        child: ListenableBuilder(
          listenable: _controller,
          builder: (context, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppTopBar(
                title: 'Notifications',
                variant: AppTopBarVariant.outlined,
                trailing: _controller.hasUnread
                    ? _ReadAllButton(onTap: _controller.markAllRead)
                    : null,
              ),
              Expanded(
                child: _Body(
                  controller: _controller,
                  unreadOnly: _unreadOnly,
                  onFilter: (value) => setState(() => _unreadOnly = value),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({
    required this.controller,
    required this.unreadOnly,
    required this.onFilter,
  });

  final NotificationsController controller;
  final bool unreadOnly;
  final ValueChanged<bool> onFilter;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;

    if (controller.isLoading && !controller.hasLoaded) {
      return const Center(child: CircularProgressIndicator());
    }

    if (controller.errorMessage case final message?) {
      return Padding(
        padding: sizing.screenPadding,
        child: AppInlineError(message: message, onRetry: controller.load),
      );
    }

    if (controller.isEmpty) {
      return Padding(
        padding: sizing.screenPadding,
        child: const AppEmptyState(
          icon: Icons.notifications_none_rounded,
          title: 'Nothing yet',
          message:
              'Booking confirmations and appointment reminders will appear '
              'here.',
        ),
      );
    }

    final all = controller.notifications;
    final shown = unreadOnly ? all.where((n) => !n.isRead).toList() : all;
    final groups = _groupByDay(shown, DateTime.now());

    return AppRefreshIndicator(
      onRefresh: controller.load,
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          sizing.screenPaddingH,
          sizing.spacingXs,
          sizing.screenPaddingH,
          sizing.spacingXxl + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          _Summary(unread: controller.unreadCount, total: all.length),
          SizedBox(height: sizing.spacingMd),
          Row(
            children: [
              _FilterChip(
                label: tr('All'),
                count: all.length,
                selected: !unreadOnly,
                onTap: () => onFilter(false),
              ),
              SizedBox(width: sizing.spacingXs),
              _FilterChip(
                label: tr('Unread'),
                count: controller.unreadCount,
                selected: unreadOnly,
                onTap: () => onFilter(true),
              ),
            ],
          ),
          SizedBox(height: sizing.spacingMd),
          if (shown.isEmpty)
            Padding(
              padding: EdgeInsets.only(top: sizing.spacingXl),
              child: const AppEmptyState(
                icon: Icons.done_all_rounded,
                title: 'You’re all caught up',
                message: 'New messages will show up here.',
              ),
            )
          else
            for (final group in groups) ...[
              _DayLabel(label: group.$1),
              _DayCard(notifications: group.$2, onOpen: controller.open),
              SizedBox(height: sizing.spacingLg),
            ],
        ],
      ),
    );
  }

  /// Consecutive runs of the same day, in list order.
  static List<(String, List<AppNotification>)> _groupByDay(
    List<AppNotification> notifications,
    DateTime now,
  ) {
    final groups = <(String, List<AppNotification>)>[];

    for (final notification in notifications) {
      final day = _dayOf(notification.sortKey, now);
      if (groups.isNotEmpty && groups.last.$1 == day) {
        groups.last.$2.add(notification);
      } else {
        groups.add((day, [notification]));
      }
    }

    return groups;
  }

  static String _dayOf(DateTime at, DateTime now) {
    if (AppDateFormat.isSameDay(at, now)) return tr('Today');
    if (AppDateFormat.isSameDay(at, now.subtract(const Duration(days: 1)))) {
      return tr('Yesterday');
    }
    return '${AppDateFormat.weekdayShort(at)}, ${AppDateFormat.dayMonth(at)}';
  }
}

/// `✓✓ Read all`, in the top bar.
class _ReadAllButton extends StatelessWidget {
  const _ReadAllButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    final radius = BorderRadius.circular(sizing.radiusPill);

    return Material(
      color: AppColors.primarySurface,
      borderRadius: radius,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: sizing.spacingSm,
            vertical: sizing.spacingXs,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.done_all_rounded,
                size: sizing.iconXs,
                color: AppColors.primary,
              ),
              SizedBox(width: sizing.spacingXxs),
              Text(
                tr('Read all'),
                style: sizing.text.metaLabel.copyWith(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// How many are new, on a slim brand card.
class _Summary extends StatelessWidget {
  const _Summary({required this.unread, required this.total});

  final int unread;
  final int total;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    final hasNew = unread > 0;

    return Container(
      padding: EdgeInsets.all(sizing.cardPadding),
      decoration: BoxDecoration(
        gradient: AppColors.brandSweep,
        borderRadius: BorderRadius.circular(sizing.radiusXl),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.22),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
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
              hasNew
                  ? Icons.notifications_active_rounded
                  : Icons.notifications_none_rounded,
              color: AppColors.onBrand,
              size: sizing.iconMd,
            ),
          ),
          SizedBox(width: sizing.spacingSm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hasNew
                      ? (unread == 1
                            ? tr('1 new update')
                            : tr('{count} new updates', {'count': unread}))
                      : tr('You’re all caught up'),
                  style: sizing.text.cardTitle.copyWith(
                    color: AppColors.onBrand,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: sizing.r(2)),
                Text(
                  tr('{total} in your care feed', {'total': total}),
                  style: sizing.text.metaLabel.copyWith(
                    color: AppColors.onBrandMuted,
                    fontWeight: FontWeight.w600,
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

/// `All 4` / `Unread 2`.
class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    final radius = BorderRadius.circular(sizing.radiusPill);
    final foreground = selected ? AppColors.onBrand : AppColors.textSecondary;

    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? AppColors.primary : AppColors.surface,
        borderRadius: radius,
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          borderRadius: radius,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: EdgeInsets.symmetric(
              horizontal: sizing.spacingSm + 2,
              vertical: sizing.spacingXs,
            ),
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(
                color: selected ? AppColors.primary : AppColors.border,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: sizing.text.metaLabel.copyWith(
                    color: foreground,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(width: sizing.spacingXxs + 2),
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: sizing.r(7),
                    vertical: sizing.r(1),
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? AppColors.onBrandSurface
                        : AppColors.surfaceMuted,
                    borderRadius: radius,
                  ),
                  child: Text(
                    '$count',
                    style: sizing.text.metaLabel.copyWith(
                      color: foreground,
                      fontWeight: FontWeight.w800,
                      fontSize: sizing.sp(11),
                    ),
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

/// `TODAY`, above its card.
class _DayLabel extends StatelessWidget {
  const _DayLabel({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;

    return Padding(
      padding: EdgeInsets.fromLTRB(sizing.spacingXxs, 0, 0, sizing.spacingXs),
      child: Text(
        label.toUpperCase(),
        style: sizing.text.metaLabel.copyWith(
          color: AppColors.textTertiary,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.1,
        ),
      ),
    );
  }
}

/// One day's messages, as one rounded card with a row each.
class _DayCard extends StatelessWidget {
  const _DayCard({required this.notifications, required this.onOpen});

  final List<AppNotification> notifications;
  final ValueChanged<AppNotification> onOpen;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    final radius = BorderRadius.circular(sizing.radiusLg);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: radius,
        border: Border.all(width: sizing.hairline, color: AppColors.border),
        boxShadow: AppColors.isDark
            ? null
            : const [
                BoxShadow(
                  color: Color(0x0D0C2B2D),
                  blurRadius: 12,
                  offset: Offset(0, 4),
                ),
              ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < notifications.length; i++) ...[
            if (i > 0)
              // Inset past the icon tile, so the rows read as one list.
              Padding(
                padding: EdgeInsetsDirectional.only(
                  start: sizing.cardPadding + sizing.r(44) + sizing.spacingSm,
                ),
                child: Divider(
                  height: sizing.hairline,
                  thickness: sizing.hairline,
                  color: AppColors.border,
                ),
              ),
            _Row(
              notification: notifications[i],
              onTap: () => onOpen(notifications[i]),
            ),
          ],
        ],
      ),
    );
  }
}

/// One message: its kind as a tile, then what it says.
class _Row extends StatelessWidget {
  const _Row({required this.notification, required this.onTap});

  final AppNotification notification;
  final VoidCallback onTap;

  (IconData, Color, Color, String) get _look => switch (notification.kind) {
    NotificationKind.bookingConfirmed => (
      Icons.event_available_rounded,
      AppColors.success,
      AppColors.successSurface,
      'Booking',
    ),
    NotificationKind.consultationReminder => (
      Icons.alarm_rounded,
      AppColors.warning,
      AppColors.warningSurface,
      'Reminder',
    ),
    NotificationKind.consultationStarting => (
      Icons.videocam_rounded,
      AppColors.primary,
      AppColors.primarySurface,
      'Starting',
    ),
    NotificationKind.general => (
      Icons.auto_awesome_rounded,
      AppColors.anonymousAccent.icon,
      AppColors.anonymousAccent.surface,
      'Update',
    ),
  };

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    final (icon, tone, toneSurface, kindLabel) = _look;
    final unread = !notification.isRead;

    return Material(
      // New messages sit on a faint wash of their own colour; read ones are
      // plain, so the eye goes to what has not been seen.
      color: unread
          ? tone.withValues(alpha: AppColors.isDark ? 0.10 : 0.05)
          : Colors.transparent,
      child: InkWell(
        onTap: unread ? onTap : null,
        child: Padding(
          padding: EdgeInsets.all(sizing.cardPadding),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: sizing.r(44),
                height: sizing.r(44),
                decoration: BoxDecoration(
                  color: unread ? tone : toneSurface,
                  borderRadius: BorderRadius.circular(sizing.r(14)),
                  boxShadow: unread
                      ? [
                          BoxShadow(
                            color: tone.withValues(alpha: 0.30),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ]
                      : null,
                ),
                child: Icon(
                  icon,
                  size: sizing.iconSm,
                  color: unread ? Colors.white : tone,
                ),
              ),
              SizedBox(width: sizing.spacingSm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text.rich(
                            TextSpan(
                              text: tr(kindLabel).toUpperCase(),
                              style: sizing.text.badgeLabel.copyWith(
                                color: tone,
                                fontSize: sizing.sp(10),
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1,
                              ),
                              children: [
                                TextSpan(
                                  text:
                                      '  ·  '
                                      '${AppDateFormat.clockTime(notification.sortKey)}',
                                  style: sizing.text.metaLabel.copyWith(
                                    fontSize: sizing.sp(11),
                                    color: AppColors.textTertiary,
                                    letterSpacing: 0,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (unread)
                          Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: sizing.r(7),
                              vertical: sizing.r(2),
                            ),
                            decoration: BoxDecoration(
                              color: tone,
                              borderRadius: BorderRadius.circular(
                                sizing.radiusPill,
                              ),
                            ),
                            child: Text(
                              tr('NEW'),
                              style: sizing.text.badgeLabel.copyWith(
                                color: Colors.white,
                                fontSize: sizing.sp(9),
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ),
                      ],
                    ),
                    SizedBox(height: sizing.r(4)),
                    Text(
                      tr(notification.title),
                      style: sizing.text.cardTitle.copyWith(
                        fontWeight: unread ? FontWeight.w800 : FontWeight.w600,
                        color: unread
                            ? AppColors.textPrimary
                            : AppColors.textSecondary,
                      ),
                    ),
                    SizedBox(height: sizing.r(3)),
                    Text(
                      tr(notification.body),
                      style: sizing.text.cardBody.copyWith(
                        height: 1.4,
                        color: unread
                            ? AppColors.textLabel
                            : AppColors.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
