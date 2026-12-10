import 'package:flutter/material.dart';

import '../../../../core/l10n/tr.dart';
import '../../../../core/responsive/app_sizing.dart';
import '../../../../core/theme/app_colors.dart';

/// What the photo sheet offers.
enum ProfilePhotoChoice { camera, gallery, remove }

/// Camera, gallery, and — only when there is a photo — remove.
Future<ProfilePhotoChoice?> showProfilePhotoSheet(
  BuildContext context, {
  required bool canRemove,
}) {
  final sizing = context.sizing;

  return showModalBottomSheet<ProfilePhotoChoice>(
    context: context,
    backgroundColor: AppColors.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(sizing.radiusXl),
      ),
    ),
    builder: (context) => _PhotoSheet(canRemove: canRemove),
  );
}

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
              onTap: () => Navigator.of(context).pop(ProfilePhotoChoice.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_rounded),
              title: Text(
                tr('Choose from gallery'),
                style: sizing.text.fieldValue,
              ),
              onTap: () =>
                  Navigator.of(context).pop(ProfilePhotoChoice.gallery),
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
                onTap: () =>
                    Navigator.of(context).pop(ProfilePhotoChoice.remove),
              ),
          ],
        ),
      ),
    );
  }
}
