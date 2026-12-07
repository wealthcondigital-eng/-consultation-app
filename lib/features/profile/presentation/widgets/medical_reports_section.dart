import 'package:flutter/material.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/l10n/tr.dart';
import '../../../../core/media/medical_report_picker.dart';
import '../../../../core/responsive/app_sizing.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_confirm_dialog.dart';
import '../../../../core/widgets/app_snackbar.dart';
import '../../../../core/widgets/document_viewer_screen.dart';
import '../../domain/entities/medical_report.dart';
import '../controllers/medical_reports_controller.dart';

/// The documents on a patient's record: lab results, scans, prescriptions.
///
/// Sits under the typed history rather than beside it, because the two are read
/// in that order — a doctor scans the summary and opens a report only when a
/// line of it needs backing up.
///
/// Adding is three taps at most, and the first is a camera: a patient with a
/// printed result in their hand is the common case by a distance, and a flow
/// that opens a file browser first makes them go and photograph it themselves
/// before they can start.
class MedicalReportsSection extends StatefulWidget {
  const MedicalReportsSection({super.key});

  @override
  State<MedicalReportsSection> createState() => _MedicalReportsSectionState();
}

class _MedicalReportsSectionState extends State<MedicalReportsSection> {
  late final MedicalReportsController _controller =
      sl<MedicalReportsController>();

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

  void _onChanged() {
    final message = _controller.errorMessage;
    if (message == null || !mounted) return;

    _controller.acknowledgeError();
    AppSnackBar.error(context, message);
  }

  Future<void> _add() async {
    // What it is, before where it comes from. The kind changes how a doctor
    // reads the row and the patient is the only one who knows it; asking after
    // the file is chosen would mean a question about a document they have
    // already stopped thinking about.
    final kind = await showModalBottomSheet<MedicalRecordKind>(
      context: context,
      backgroundColor: AppColors.surface,
      showDragHandle: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(context.sizing.radiusXl),
        ),
      ),
      builder: (_) => const _KindSheet(),
    );

    if (kind == null || !mounted) return;

    final source = await showModalBottomSheet<ReportSource>(
      context: context,
      backgroundColor: AppColors.surface,
      showDragHandle: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(context.sizing.radiusXl),
        ),
      ),
      builder: (_) => _SourceSheet(kind: kind),
    );

    if (source == null || !mounted) return;

    final picked = await sl<MedicalReportPicker>().pick(source);
    if (picked == null || !mounted) return;

    // The file's own name, which the API keeps when no title is given. A prompt
    // for a title here would put a text field between a patient and the one
    // thing they came to do; renaming can come later, and mostly will not.
    final added = await _controller.add(filePath: picked.localPath, kind: kind);

    if (added && mounted) {
      AppSnackBar.success(context, switch (kind) {
        MedicalRecordKind.prescription => tr(
          'Prescription added to your record.',
        ),
        MedicalRecordKind.report => tr('Report added to your record.'),
      });
    }
  }

  Future<void> _remove(MedicalReport report) async {
    final confirmed = await AppConfirmDialog.show(
      context,
      title: 'Remove this report?',
      message: tr(
        '{title} will be deleted from your record. Doctors you consult will '
        'no longer see it.',
        {'title': report.title},
      ),
      confirmLabel: 'Remove',
      icon: Icons.delete_outline_rounded,
      tone: AppConfirmTone.destructive,
    );

    if (confirmed) await _controller.remove(report);
  }

  void _open(MedicalReport report) {
    Navigator.of(context).pushNamed(
      AppRoutes.documentViewer,
      arguments: DocumentViewerArgs(
        title: report.title,
        subtitle: '${report.fileName} · ${report.sizeLabel}',
        path: report.filePath,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;

    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final items = _controller.items;
        final busy = _controller.isUploading;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _RecordsSummary(
              prescriptions: items
                  .where((r) => r.kind == MedicalRecordKind.prescription)
                  .length,
              reports: items
                  .where((r) => r.kind == MedicalRecordKind.report)
                  .length,
              isLoading: _controller.isInitialLoad,
            ),
            SizedBox(height: sizing.spacingLg),
            Row(
              children: [
                Expanded(
                  child: Text(
                    tr('Medical records'),
                    style: sizing.text.sectionTitle,
                  ),
                ),
                _AddButton(isBusy: busy, onTap: busy ? null : _add),
              ],
            ),
            SizedBox(height: sizing.spacingSm),
            if (_controller.isInitialLoad)
              Padding(
                padding: EdgeInsets.symmetric(vertical: sizing.spacingMd),
                child: const Center(child: CircularProgressIndicator()),
              )
            else if (items.isEmpty)
              _Empty(onAdd: busy ? null : _add)
            else
              // Prescriptions first, under their own heading. A doctor opening
              // this in the first minute of a call is looking for what the
              // patient is taking, and a scan from two years ago sitting above
              // it is a scan they have to scroll past.
              for (final kind in MedicalRecordKind.values)
                if (items.where((r) => r.kind == kind) case final group
                    when group.isNotEmpty) ...[
                  _GroupLabel(kind: kind, count: group.length),
                  SizedBox(height: sizing.spacingXs),
                  for (final report in group) ...[
                    if (report != group.first)
                      SizedBox(height: sizing.spacingSm),
                    _ReportRow(
                      report: report,
                      onOpen: () => _open(report),
                      onRemove: () => _remove(report),
                    ),
                  ],
                  SizedBox(height: sizing.spacingSm),
                ],
          ],
        );
      },
    );
  }
}

/// The two kinds' colours: green for what the patient takes, blue for the
/// evidence. Tinted rather than solid so they sit on either theme.
(Color, Color, IconData) _kindStyle(MedicalRecordKind kind) {
  final color = switch (kind) {
    MedicalRecordKind.prescription => AppColors.successStrong,
    MedicalRecordKind.report => const Color(0xFF3B82F6),
  };
  return (
    color,
    color.withValues(alpha: AppColors.isDark ? 0.20 : 0.11),
    switch (kind) {
      MedicalRecordKind.prescription => Icons.medication_rounded,
      MedicalRecordKind.report => Icons.biotech_rounded,
    },
  );
}

/// The top of the screen: what this is, who sees it, and how much is on it.
///
/// On the brand gradient, so it reads as the page's headline rather than as
/// one more card, with the two counts a patient checks before a call — "is my
/// prescription on there?" — answered without scrolling.
class _RecordsSummary extends StatelessWidget {
  const _RecordsSummary({
    required this.prescriptions,
    required this.reports,
    required this.isLoading,
  });

  final int prescriptions;
  final int reports;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    final radius = BorderRadius.circular(sizing.radiusXl);

    return Container(
      padding: EdgeInsets.all(sizing.cardPadding),
      decoration: BoxDecoration(
        gradient: AppColors.brandSweep,
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(
              alpha: AppColors.isDark ? 0.0 : 0.22,
            ),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: sizing.r(44),
                height: sizing.r(44),
                decoration: BoxDecoration(
                  color: AppColors.onBrandSurface,
                  borderRadius: BorderRadius.circular(sizing.radiusMd),
                  border: Border.all(color: AppColors.onBrandBorder),
                ),
                child: Icon(
                  Icons.folder_shared_rounded,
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
                      tr('Your health records'),
                      style: sizing.text.cardTitleLarge.copyWith(
                        color: AppColors.onBrand,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: sizing.spacingXxs),
                    Text(
                      tr(
                        'Upload your prescriptions, lab reports and scans. '
                        'Only a doctor in a consultation with you can see '
                        'them.',
                      ),
                      style: sizing.text.bodySmall.copyWith(
                        color: AppColors.onBrandMuted,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: sizing.spacingMd),
          Row(
            children: [
              Expanded(
                child: _Stat(
                  icon: Icons.medication_rounded,
                  value: isLoading ? '–' : '$prescriptions',
                  label: tr('Prescriptions'),
                ),
              ),
              SizedBox(width: sizing.spacingSm),
              Expanded(
                child: _Stat(
                  icon: Icons.biotech_rounded,
                  value: isLoading ? '–' : '$reports',
                  label: tr('Reports'),
                ),
              ),
            ],
          ),
          SizedBox(height: sizing.spacingSm),
          Row(
            children: [
              Icon(
                Icons.lock_rounded,
                size: sizing.iconXs * 0.8,
                color: AppColors.onBrandMuted,
              ),
              SizedBox(width: sizing.spacingXxs + 2),
              Expanded(
                child: Text(
                  tr('Private to you and your doctor'),
                  style: sizing.text.metaLabel.copyWith(
                    color: AppColors.onBrandMuted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.value, required this.label});

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: sizing.spacingSm,
        vertical: sizing.spacingSm,
      ),
      decoration: BoxDecoration(
        color: AppColors.onBrandSurface,
        borderRadius: BorderRadius.circular(sizing.radiusMd),
        border: Border.all(color: AppColors.onBrandBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                value,
                style: sizing.text.cardTitleLarge.copyWith(
                  color: AppColors.onBrand,
                  fontWeight: FontWeight.w800,
                  fontSize: sizing.sp(22),
                  height: 1.1,
                ),
              ),
              const Spacer(),
              Icon(icon, size: sizing.iconSm, color: AppColors.onBrandMuted),
            ],
          ),
          SizedBox(height: sizing.r(2)),
          Text(
            label,
            style: sizing.text.metaLabel.copyWith(
              color: AppColors.onBrandMuted,
              fontWeight: FontWeight.w600,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

/// "+ Add", as a filled pill so the one action on the list is unmistakable.
class _AddButton extends StatelessWidget {
  const _AddButton({required this.isBusy, required this.onTap});

  final bool isBusy;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    final radius = BorderRadius.circular(sizing.radiusPill);

    return Material(
      color: onTap == null && !isBusy
          ? AppColors.primary.withValues(alpha: 0.4)
          : AppColors.primary,
      borderRadius: radius,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            sizing.spacingSm,
            sizing.r(7),
            sizing.spacingMd,
            sizing.r(7),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isBusy)
                SizedBox.square(
                  dimension: sizing.iconXs,
                  child: const CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation(Colors.white),
                  ),
                )
              else
                Icon(
                  Icons.add_rounded,
                  size: sizing.iconSm,
                  color: Colors.white,
                ),
              SizedBox(width: sizing.spacingXxs + 2),
              Text(
                isBusy ? tr('Adding…') : tr('Add'),
                style: sizing.text.sectionAction.copyWith(color: Colors.white),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// `PRESCRIPTIONS · 2` over its group.
class _GroupLabel extends StatelessWidget {
  const _GroupLabel({required this.kind, required this.count});

  final MedicalRecordKind kind;
  final int count;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    final (color, _, _) = _kindStyle(kind);

    return Row(
      children: [
        Container(
          width: sizing.r(8),
          height: sizing.r(8),
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        SizedBox(width: sizing.spacingXs),
        Text(
          '${tr(kind.sectionTitle).toUpperCase()} · $count',
          style: sizing.text.metaLabel.copyWith(
            color: AppColors.textSecondary,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
          ),
        ),
      ],
    );
  }
}

/// Prescription or report.
///
/// Two plain choices with no verification language on either. A patient
/// photographing a printout from any clinic and a doctor issuing one here both
/// land on the record as prescriptions; nothing marks one as approved, because
/// nothing here is in a position to judge that.
class _KindSheet extends StatelessWidget {
  const _KindSheet();

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          sizing.screenPaddingH,
          0,
          sizing.screenPaddingH,
          sizing.spacingMd,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(tr('What are you adding?'), style: sizing.text.sectionTitle),
            SizedBox(height: sizing.spacingXxs),
            Text(
              tr('Your doctor sees both during a consultation.'),
              style: sizing.text.cardSubtitle,
            ),
            SizedBox(height: sizing.spacingMd),
            _KindRow(
              icon: Icons.medication_rounded,
              label: 'Prescription',
              note: 'Medicines a doctor has prescribed you',
              kind: MedicalRecordKind.prescription,
            ),
            _KindRow(
              icon: Icons.description_rounded,
              label: 'Report or document',
              note: 'A lab result, a scan, a discharge summary',
              kind: MedicalRecordKind.report,
              showDivider: false,
            ),
          ],
        ),
      ),
    );
  }
}

class _KindRow extends StatelessWidget {
  const _KindRow({
    required this.icon,
    required this.label,
    required this.note,
    required this.kind,
    this.showDivider = true,
  });

  final IconData icon;
  final String label;
  final String note;
  final MedicalRecordKind kind;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;

    return Column(
      children: [
        InkWell(
          onTap: () => Navigator.of(context).pop(kind),
          borderRadius: BorderRadius.circular(sizing.radiusMd),
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: sizing.spacingSm),
            child: Row(
              children: [
                Icon(icon, size: sizing.iconMd, color: AppColors.primary),
                SizedBox(width: sizing.spacingSm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(tr(label), style: sizing.text.cardTitle),
                      Text(tr(note), style: sizing.text.cardSubtitle),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  size: sizing.iconSm,
                  color: AppColors.textTertiary,
                ),
              ],
            ),
          ),
        ),
        if (showDivider) Divider(height: 1, color: AppColors.border),
      ],
    );
  }
}

/// Where a report comes from. Camera first, because that is what most of them
/// are: a printed result held under a lamp.
class _SourceSheet extends StatelessWidget {
  const _SourceSheet({required this.kind});

  final MedicalRecordKind kind;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          sizing.screenPaddingH,
          0,
          sizing.screenPaddingH,
          sizing.spacingMd,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(switch (kind) {
              MedicalRecordKind.prescription => tr('Add a prescription'),
              MedicalRecordKind.report => tr('Add a report'),
            }, style: sizing.text.sectionTitle),
            SizedBox(height: sizing.spacingXxs),
            Text(switch (kind) {
              MedicalRecordKind.prescription => tr(
                'A photo of the printout, or the PDF a doctor sent you.',
              ),
              MedicalRecordKind.report => tr(
                'A lab result, a scan, or a discharge summary.',
              ),
            }, style: sizing.text.cardSubtitle),
            SizedBox(height: sizing.spacingMd),
            _SourceRow(
              icon: Icons.photo_camera_rounded,
              label: 'Take a photo',
              note: 'Hold the page flat and fill the frame',
              source: ReportSource.camera,
            ),
            _SourceRow(
              icon: Icons.photo_library_rounded,
              label: 'Choose from gallery',
              note: 'A photo you have already taken',
              source: ReportSource.gallery,
            ),
            _SourceRow(
              icon: Icons.attach_file_rounded,
              label: 'Choose a file',
              note: 'A PDF your lab or hospital sent you',
              source: ReportSource.file,
              showDivider: false,
            ),
          ],
        ),
      ),
    );
  }
}

class _SourceRow extends StatelessWidget {
  const _SourceRow({
    required this.icon,
    required this.label,
    required this.note,
    required this.source,
    this.showDivider = true,
  });

  final IconData icon;
  final String label;
  final String note;
  final ReportSource source;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;

    return Column(
      children: [
        InkWell(
          onTap: () => Navigator.of(context).pop(source),
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: sizing.spacingSm),
            child: Row(
              children: [
                Container(
                  width: sizing.iconChipSize * 0.75,
                  height: sizing.iconChipSize * 0.75,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.primarySurface,
                    borderRadius: BorderRadius.circular(sizing.radiusSm),
                  ),
                  child: Icon(
                    icon,
                    size: sizing.iconSm,
                    color: AppColors.primary,
                  ),
                ),
                SizedBox(width: sizing.spacingSm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(tr(label), style: sizing.text.cardTitle),
                      SizedBox(height: sizing.spacingXxs * 0.5),
                      Text(tr(note), style: sizing.text.metaLabel),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        if (showDivider)
          Container(height: sizing.hairline, color: AppColors.dividerFaint),
      ],
    );
  }
}

class _ReportRow extends StatelessWidget {
  const _ReportRow({
    required this.report,
    required this.onOpen,
    required this.onRemove,
  });

  final MedicalReport report;
  final VoidCallback onOpen;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    final radius = BorderRadius.circular(sizing.radiusLg);
    final (color, surface, icon) = _kindStyle(report.kind);

    return Material(
      color: AppColors.surface,
      borderRadius: radius,
      child: InkWell(
        onTap: onOpen,
        borderRadius: radius,
        child: Container(
          padding: EdgeInsetsDirectional.fromSTEB(
            sizing.spacingSm + sizing.r(2),
            sizing.spacingSm + sizing.r(2),
            sizing.r(4),
            sizing.spacingSm + sizing.r(2),
          ),
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(width: sizing.hairline, color: AppColors.border),
          ),
          child: Row(
            children: [
              Container(
                width: sizing.r(46),
                height: sizing.r(46),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(sizing.radiusMd),
                ),
                child: Icon(icon, size: sizing.iconMd, color: color),
              ),
              SizedBox(width: sizing.spacingSm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      report.title,
                      style: sizing.text.cardTitle.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    SizedBox(height: sizing.r(3)),
                    // This section lives on the patient's own profile, so the
                    // authorship reads from their end.
                    Text(
                      report.detailLabelFor(asDoctor: false),
                      style: sizing.text.metaLabel.copyWith(
                        color: AppColors.textSecondary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    SizedBox(height: sizing.spacingXs),
                    Wrap(
                      spacing: sizing.spacingXxs + 2,
                      runSpacing: sizing.spacingXxs,
                      children: [
                        // The glyph says which viewer opens, which is the one
                        // thing a row of similarly-named scans does not
                        // otherwise tell you.
                        _Tag(
                          icon: report.isPdf
                              ? Icons.picture_as_pdf_rounded
                              : Icons.image_rounded,
                          label: report.isPdf ? 'PDF' : tr('Image'),
                          color: AppColors.textSecondary,
                          surface: AppColors.surfaceMuted,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: onRemove,
                icon: Icon(Icons.delete_outline_rounded, size: sizing.iconSm),
                color: AppColors.textTertiary,
                tooltip: tr('Remove'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({
    required this.label,
    required this.color,
    required this.surface,
    this.icon,
  });

  final String label;
  final Color color;
  final Color surface;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;
    final icon = this.icon;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: sizing.spacingXs,
        vertical: sizing.r(2),
      ),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(sizing.radiusPill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: sizing.r(12), color: color),
            SizedBox(width: sizing.r(3)),
          ],
          Text(
            label,
            style: sizing.text.badgeLabel.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Nothing uploaded yet.
///
/// Says what a report is *for* rather than that the list is empty. A patient
/// who has never uploaded one does not know whether this is a filing cabinet
/// for their own benefit or something the doctor will actually read — and
/// shows the three ways in, so they know a photo is enough.
class _Empty extends StatelessWidget {
  const _Empty({required this.onAdd});

  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;

    return DottedBorderBox(
      onTap: onAdd,
      child: Column(
        children: [
          Container(
            width: sizing.r(60),
            height: sizing.r(60),
            decoration: BoxDecoration(
              color: AppColors.primarySurface,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.upload_file_rounded,
              size: sizing.r(28),
              color: AppColors.primary,
            ),
          ),
          SizedBox(height: sizing.spacingSm),
          Text(
            tr('Add a lab result or scan'),
            style: sizing.text.cardTitle.copyWith(fontWeight: FontWeight.w800),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: sizing.spacingXxs),
          Text(
            tr(
              'The doctor can open it during your consultation, so you do not '
              'have to read numbers out.',
            ),
            style: sizing.text.bodySmall.copyWith(
              color: AppColors.textSecondary,
            ),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: sizing.spacingMd),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: sizing.spacingXs,
            runSpacing: sizing.spacingXs,
            children: [
              _SourceHint(icon: Icons.photo_camera_rounded, label: 'Camera'),
              _SourceHint(icon: Icons.photo_library_rounded, label: 'Gallery'),
              _SourceHint(icon: Icons.picture_as_pdf_rounded, label: 'PDF'),
            ],
          ),
        ],
      ),
    );
  }
}

class _SourceHint extends StatelessWidget {
  const _SourceHint({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: sizing.spacingSm,
        vertical: sizing.r(5),
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(sizing.radiusPill),
        border: Border.all(width: sizing.hairline, color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: sizing.iconXs, color: AppColors.primary),
          SizedBox(width: sizing.spacingXxs + 1),
          Text(
            tr(label),
            style: sizing.text.metaLabel.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// A dashed panel that reads as a drop target.
///
/// Dashed rather than solid on purpose: a solid card at this size looks like
/// content that failed to load, where a dashed one reads as a space waiting to
/// be filled.
class DottedBorderBox extends StatelessWidget {
  const DottedBorderBox({super.key, required this.child, this.onTap});

  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final sizing = context.sizing;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(sizing.radiusLg),
      child: CustomPaint(
        painter: _DashedBorderPainter(radius: sizing.radiusLg),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: sizing.cardPadding,
            vertical: sizing.spacingLg,
          ),
          child: child,
        ),
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter({required this.radius});

  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.border
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    final rect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );

    // Walked as a path rather than drawn as four dashed lines, so the dashes
    // carry on round the corners instead of stopping at them.
    for (final metric in (Path()..addRRect(rect)).computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        canvas.drawPath(metric.extractPath(distance, distance + 6), paint);
        distance += 11;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter oldDelegate) =>
      oldDelegate.radius != radius;
}
