import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter/services.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/l10n/tr.dart';
import '../../../../core/responsive/app_sizing.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_choice_chips.dart';
import '../../../../core/widgets/app_top_bar.dart';
import '../../../../core/widgets/responsive_page.dart';
import '../../../anonymous/domain/entities/anonymous_session.dart';
import '../../../consultation/domain/entities/consultation_mode.dart';
import '../../domain/entities/doctor.dart';
import '../../domain/entities/doctor_list_filter.dart';
import '../../domain/entities/speciality.dart';
import '../../../home/presentation/widgets/speciality_tile.dart'
    show SpecialityArt;
import '../../../consultation/presentation/widgets/consultation_mode_sheet.dart';
import '../../../payment/presentation/screens/payment_screen.dart';
import '../../../scheduling/presentation/screens/schedule_consultation_screen.dart';
import '../controllers/doctor_list_controller.dart';
import '../widgets/doctor_list_card.dart';
import 'doctor_detail_screen.dart';

/// Which listing to show. A null [speciality] lists every doctor.
class DoctorListArgs {
  const DoctorListArgs({
    this.speciality,
    this.mode,
    this.instantOnly = false,
    this.anonymousSession,
    this.searchFirst = false,
  });

  final Speciality? speciality;

  /// The call type already chosen. When set, doctors who do not take it are
  /// left out — the patient cannot book what the doctor does not offer.
  final ConsultationMode? mode;

  /// True when this list was opened from Instant Consultation.
  final bool instantOnly;

  /// Set when the patient is consulting under an alias. Booking then rings the
  /// doctor under that alias rather than going through scheduling.
  final AnonymousSession? anonymousSession;

  /// Opened from a search bar: titled Search, keyboard up on arrival.
  final bool searchFirst;

  bool get isAnonymous => anonymousSession != null;
}

/// Browse and book the doctors in a speciality.
class DoctorListScreen extends StatefulWidget {
  const DoctorListScreen({super.key, this.args = const DoctorListArgs()});

  final DoctorListArgs args;

  @override
  State<DoctorListScreen> createState() => _DoctorListScreenState();
}

class _DoctorListScreenState extends State<DoctorListScreen> {
  late final DoctorListController _controller = sl<DoctorListController>();
  final TextEditingController _searchTextController = TextEditingController();

  /// The speciality shortcut picked on the Search screen, or null. Narrows the
  /// results on this screen only; the controller's search is untouched.
  _Shortcut? _shortcut;

  /// The shortcuts are for the open Search screen — a listing already scoped
  /// to a speciality, or to doctors free right now, has no use for them.
  bool get _showShortcuts =>
      widget.args.searchFirst && widget.args.speciality == null;

  /// Puts the listing back to every doctor: the box, the shortcut and the
  /// chip row.
  void _clearSearch() {
    _searchTextController.clear();
    _controller
      ..changeQuery('')
      ..changeFilter(DoctorListFilter.all);
    setState(() => _shortcut = null);
  }

  Speciality? get _speciality => widget.args.speciality;

  String get _title => switch (widget.args) {
    DoctorListArgs(searchFirst: true) => 'Search',
    DoctorListArgs(isAnonymous: true) => 'Doctors Online',
    DoctorListArgs(instantOnly: true) => 'Available Doctors',
    _ => _speciality?.listingHeading ?? 'Verified Doctors',
  };

  String get _searchHint =>
      _speciality?.searchHint ??
      (widget.args.searchFirst
          ? 'Search by doctor name or speciality'
          : 'Search doctors');

  @override
  void initState() {
    super.initState();
    _controller.load(
      specialityId: _speciality?.id,
      // Opened from Instant Consultation: list only doctors who can take a
      // call this minute. Showing someone who cannot answer is the difference
      // between a list and a waiting room.
      availableNow: widget.args.instantOnly,
    );
  }

  @override
  void dispose() {
    _searchTextController.dispose();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _book(Doctor doctor) async {
    // The call type chosen from Consult Now is retained through browsing.
    final mode =
        widget.args.mode ??
        await ConsultationModeSheet.show(context, doctor: doctor);
    if (mode == null || !mounted) return;

    // An anonymous consult rings this doctor under the alias, through the same
    // matching flow as any other instant consultation. It used to open a chat
    // thread against a stub instead: no consultation was filed, the doctor was
    // never told anyone wanted them, and the alias never left the device.
    if (widget.args.anonymousSession case final session?) {
      // Booking under an alias is the same consultation filed for later, so it
      // goes through the same slot picker as any other booking and carries the
      // session with it. Without this branch an anonymous patient who chose
      // "Book a slot" was rung immediately instead.
      if (session.isScheduled) {
        await Navigator.of(context).pushNamed(
          AppRoutes.scheduleConsultation,
          arguments: ScheduleConsultationArgs(
            doctor: doctor,
            mode: mode,
            anonymousSession: session,
          ),
        );
        return;
      }

      // Through payment, like every other instant consultation. The alias
      // travels with it and is carried on to matching by the confirmation.
      await Navigator.of(context).pushNamed(
        AppRoutes.payment,
        arguments: PaymentArgs(
          doctor: doctor,
          mode: mode,
          anonymousSession: session,
        ),
      );
      return;
    }

    // An instant consult rings this doctor now — there is no slot to pick, so
    // payment is the only step between choosing them and their phone ringing.
    //
    // **Through payment, not straight to matching**, and that was the hole: this
    // path filed the consultation and rang the doctor without charging for it
    // at all. Only consultations booked for later were ever paid for, so the
    // fastest way to get a free consultation was to ask for one now. Payment
    // carries no `scheduledAt`, which is what tells the flow to go on to
    // matching once it settles rather than to a confirmed appointment.
    if (widget.args.instantOnly) {
      await Navigator.of(context).pushNamed(
        AppRoutes.payment,
        arguments: PaymentArgs(doctor: doctor, mode: mode),
      );
      return;
    }

    await Navigator.of(context).pushNamed(
      AppRoutes.scheduleConsultation,
      arguments: ScheduleConsultationArgs(doctor: doctor, mode: mode),
    );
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
        child: ListenableBuilder(
          listenable: _controller,
          builder: (context, _) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppTopBar(title: _title),
                // Search and filters stay put while the results scroll.
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    sizing.screenPaddingH,
                    0,
                    sizing.screenPaddingH,
                    sizing.spacingMd,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _SearchBox(
                        hint: _searchHint,
                        controller: _searchTextController,
                        onChanged: _controller.changeQuery,
                        autofocus: widget.args.searchFirst,
                      ),
                      if (_showShortcuts) ...[
                        SizedBox(height: sizing.spacingMd),
                        _ShortcutRow(
                          selected: _shortcut,
                          onSelected: (shortcut) => setState(
                            () => _shortcut = _shortcut == shortcut
                                ? null
                                : shortcut,
                          ),
                        ),
                      ],
                      SizedBox(height: sizing.spacingSm),
                      AppChoiceChips<DoctorListFilter>(
                        options: DoctorListFilter.values,
                        selected: _controller.filter,
                        labelOf: (filter) => filter.label,
                        onSelected: _controller.changeFilter,
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: _Results(
                    controller: _controller,
                    args: widget.args,
                    shortcut: _shortcut,
                    onBook: _book,
                    onClearSearch: _clearSearch,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Results extends StatelessWidget {
  const _Results({
    required this.controller,
    required this.args,
    required this.shortcut,
    required this.onBook,
    required this.onClearSearch,
  });

  final DoctorListController controller;
  final DoctorListArgs args;
  final _Shortcut? shortcut;
  final ValueChanged<Doctor> onBook;
  final VoidCallback onClearSearch;

  /// The doctors this listing can actually offer: what the search and chips
  /// left, narrowed to who is free now and who takes the chosen call type.
  List<Doctor> get _bookableDoctors {
    return controller.visibleDoctors.where((doctor) {
      if (args.instantOnly && !doctor.isAvailableNow) return false;
      if (args.mode case final mode? when !doctor.supports(mode)) return false;
      if (shortcut case final shortcut? when !shortcut.covers(doctor)) {
        return false;
      }
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;

    if (controller.isInitialLoad) {
      return const Center(child: CircularProgressIndicator());
    }

    if (controller.errorMessage != null) {
      return _Message(
        icon: Icons.cloud_off_rounded,
        title: controller.errorMessage!,
        actionLabel: 'Retry',
        onAction: controller.load,
      );
    }

    if (controller.isFilteredEmpty) {
      return _Message(
        icon: Icons.search_off_rounded,
        title: 'No doctors match your search.',
        subtitle: 'Try another name or speciality, or clear the filters.',
        actionLabel: 'Clear search',
        onAction: onClearSearch,
      );
    }

    final doctors = _bookableDoctors;
    if (doctors.isEmpty && shortcut != null) {
      return _Message(
        icon: Icons.search_off_rounded,
        title: 'No doctors match your search.',
        subtitle: 'Try another name or speciality, or clear the filters.',
        actionLabel: 'Clear search',
        onAction: onClearSearch,
      );
    }
    if (doctors.isEmpty) {
      return _Message(
        icon: Icons.person_search_rounded,
        subtitle: 'Check back in a little while, or try another speciality.',
        title: switch (args.mode) {
          final mode? => tr(
            'No doctor here is taking {mode} calls right now.',
            {'mode': tr(mode.shortLabel).toLowerCase()},
          ),
          null => 'No doctors listed here yet.',
        },
      );
    }

    final availableCount = doctors.where((d) => d.isAvailableNow).length;

    return ListView.separated(
      padding: EdgeInsets.fromLTRB(
        sizing.screenPaddingH,
        0,
        sizing.screenPaddingH,
        sizing.spacingXxl,
      ),
      // The listing is short — every doctor, not a feed — so the whole of it
      // is laid out ahead rather than card by card at the edge.
      scrollCacheExtent: ScrollCacheExtent.pixels(sizing.r(800)),
      itemCount: doctors.length + 1,
      separatorBuilder: (_, index) =>
          SizedBox(height: index == 0 ? sizing.spacingXs : sizing.spacingSm),
      itemBuilder: (context, index) {
        if (index == 0) {
          return _ResultCount(total: doctors.length, available: availableCount);
        }
        final doctor = doctors[index - 1];

        return DoctorListCard(
          doctor: doctor,
          // An anonymous consult starts the moment the doctor is chosen, so
          // the button says what actually happens.
          actionLabel: args.isAnonymous ? 'Start Consultation' : null,
          onBook: () => onBook(doctor),
          // The card itself opens their profile. The button still books
          // directly for anyone who already knows who they want — a listing
          // where the only way to read about somebody is to book them is a
          // listing that makes the decision for you.
          onTap: () => Navigator.of(context).pushNamed(
            AppRoutes.doctorDetail,
            arguments: DoctorDetailArgs(
              doctor: doctor,
              mode: args.mode,
              anonymousSession: args.anonymousSession,
            ),
          ),
        );
      },
    );
  }
}

/// "5 doctors · 3 available now", above the first card.
class _ResultCount extends StatelessWidget {
  const _ResultCount({required this.total, required this.available});

  final int total;
  final int available;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;

    return Row(
      children: [
        Text(
          total == 1
              ? tr('1 doctor')
              : tr('{count} doctors', {'count': '$total'}),
          style: sizing.text.metaLabel.copyWith(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (available > 0) ...[
          SizedBox(width: sizing.spacingXs),
          Container(
            width: sizing.r(6),
            height: sizing.r(6),
            decoration: BoxDecoration(
              color: AppColors.success,
              shape: BoxShape.circle,
            ),
          ),
          SizedBox(width: sizing.spacingXxs),
          Flexible(
            child: Text(
              tr('{count} available now', {'count': '$available'}),
              style: sizing.text.metaLabel.copyWith(
                color: AppColors.successStrong,
                fontWeight: FontWeight.w600,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ],
    );
  }
}

/// The search input: a raised pill with the glass of a search icon at the
/// front, a teal ring while typing, and a clear button once there is text.
class _SearchBox extends StatefulWidget {
  const _SearchBox({
    required this.hint,
    required this.controller,
    required this.onChanged,
    this.autofocus = false,
  });

  final String hint;
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final bool autofocus;

  @override
  State<_SearchBox> createState() => _SearchBoxState();
}

class _SearchBoxState extends State<_SearchBox> {
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(_rebuild);
    widget.controller.addListener(_rebuild);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_rebuild);
    _focus
      ..removeListener(_rebuild)
      ..dispose();
    super.dispose();
  }

  void _rebuild() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    final focused = _focus.hasFocus;
    final radius = BorderRadius.circular(sizing.radiusPill);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      height: sizing.inputHeight,
      padding: EdgeInsetsDirectional.only(
        start: sizing.r(6),
        end: sizing.spacingXs,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: radius,
        border: Border.all(
          width: focused ? sizing.r(1.5) : sizing.hairline,
          color: focused ? AppColors.primary : AppColors.border,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.isDark
                ? const Color(0x40000000)
                : const Color(0x140A2E30),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: sizing.inputHeight - sizing.r(14),
            height: sizing.inputHeight - sizing.r(14),
            decoration: BoxDecoration(
              color: AppColors.primarySurface,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.search_rounded,
              size: sizing.iconSm,
              color: AppColors.primary,
            ),
          ),
          SizedBox(width: sizing.spacingSm),
          Expanded(
            child: TextField(
              controller: widget.controller,
              focusNode: _focus,
              autofocus: widget.autofocus,
              textInputAction: TextInputAction.search,
              style: sizing.text.fieldValue,
              cursorColor: AppColors.primary,
              decoration: InputDecoration(
                isDense: true,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
                contentPadding: EdgeInsets.zero,
                hintText: tr(widget.hint),
                hintStyle: sizing.text.fieldPlaceholder,
              ),
              onChanged: widget.onChanged,
            ),
          ),
          if (widget.controller.text.isNotEmpty)
            Semantics(
              button: true,
              label: tr('Clear search'),
              excludeSemantics: true,
              child: InkWell(
                onTap: () {
                  widget.controller.clear();
                  widget.onChanged('');
                },
                customBorder: const CircleBorder(),
                child: Container(
                  width: sizing.r(28),
                  height: sizing.r(28),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceMuted,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.close_rounded,
                    size: sizing.iconXs,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A speciality picked from the Search screen's shortcut row, in the words a
/// patient would use, with the substrings of a doctor's free-text speciality
/// that count as a match.
enum _Shortcut {
  general(SpecialitySymbol.general, 'General', [
    'general',
    'physician',
    'medicine',
    'family',
  ]),
  heart(SpecialitySymbol.cardiology, 'Heart', ['cardio', 'heart']),
  children(SpecialitySymbol.paediatrics, 'Children', [
    'pediatric',
    'paediatric',
    'child',
  ]),
  skin(SpecialitySymbol.dermatology, 'Skin', ['dermat', 'skin']),
  teeth(SpecialitySymbol.dentistry, 'Teeth', ['dent', 'oral']),
  mind(SpecialitySymbol.mentalHealth, 'Mind', [
    'psych',
    'stress',
    'mental',
    'counsel',
  ]),
  bones(SpecialitySymbol.orthopaedics, 'Bones', ['ortho', 'bone', 'physio']),
  women(SpecialitySymbol.gynaecology, "Women's health", [
    'gyn',
    'obstet',
    'women',
  ]);

  const _Shortcut(this.symbol, this.label, this.terms);

  final SpecialitySymbol symbol;
  final String label;
  final List<String> terms;

  bool covers(Doctor doctor) {
    final speciality = doctor.speciality.toLowerCase();
    return terms.any(speciality.contains);
  }
}

/// "Browse by speciality": a sideways row of picture chips under the search
/// box, for the patient who knows what hurts but not what the doctor is called.
class _ShortcutRow extends StatelessWidget {
  const _ShortcutRow({required this.selected, required this.onSelected});

  final _Shortcut? selected;
  final ValueChanged<_Shortcut> onSelected;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          tr('Browse by speciality'),
          style: sizing.text.metaLabel.copyWith(
            color: AppColors.textSecondary,
            fontWeight: FontWeight.w700,
          ),
        ),
        SizedBox(height: sizing.spacingXs),
        SizedBox(
          height: sizing.r(40),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            itemCount: _Shortcut.values.length,
            separatorBuilder: (_, _) => SizedBox(width: sizing.spacingXs),
            itemBuilder: (context, index) {
              final shortcut = _Shortcut.values[index];
              final isSelected = shortcut == selected;
              final radius = BorderRadius.circular(sizing.radiusPill);

              return Semantics(
                button: true,
                selected: isSelected,
                child: Material(
                  color: isSelected
                      ? AppColors.primarySurface
                      : AppColors.surface,
                  borderRadius: radius,
                  child: InkWell(
                    onTap: () => onSelected(shortcut),
                    borderRadius: radius,
                    child: Container(
                      padding: EdgeInsetsDirectional.only(
                        start: sizing.r(4),
                        end: sizing.spacingSm,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: radius,
                        border: Border.all(
                          width: isSelected ? sizing.r(1.5) : sizing.hairline,
                          color: isSelected
                              ? AppColors.primary
                              : AppColors.border,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SpecialityArt(
                            symbol: shortcut.symbol,
                            size: sizing.r(30),
                          ),
                          SizedBox(width: sizing.spacingXs),
                          Text(
                            tr(shortcut.label),
                            style: sizing.text.chipLabel.copyWith(
                              color: isSelected
                                  ? AppColors.primaryDeep
                                  : AppColors.textPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    final subtitle = this.subtitle;

    return Center(
      child: SingleChildScrollView(
        padding: sizing.screenPadding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: sizing.r(76),
              height: sizing.r(76),
              decoration: BoxDecoration(
                color: AppColors.primarySurface,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: sizing.r(34), color: AppColors.primary),
            ),
            SizedBox(height: sizing.spacingMd),
            Text(
              tr(title),
              style: sizing.text.cardTitle.copyWith(
                fontWeight: FontWeight.w800,
              ),
              textAlign: TextAlign.center,
            ),
            if (subtitle != null) ...[
              SizedBox(height: sizing.spacingXxs),
              Text(
                tr(subtitle),
                style: sizing.text.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                ),
                textAlign: TextAlign.center,
              ),
            ],
            if (actionLabel != null && onAction != null) ...[
              SizedBox(height: sizing.spacingMd),
              OutlinedButton.icon(
                onPressed: onAction,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  side: BorderSide(color: AppColors.primary),
                  shape: const StadiumBorder(),
                ),
                icon: Icon(Icons.refresh_rounded, size: sizing.iconSm),
                label: Text(tr(actionLabel!), style: sizing.text.sectionAction),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
