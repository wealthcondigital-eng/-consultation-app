import 'package:flutter/foundation.dart';

import '../../../../core/error/failure.dart';
import '../../../../core/media/profile_photo_picker.dart';
import '../../domain/entities/blood_group.dart';
import '../../domain/entities/gender.dart';
import '../../domain/entities/patient_account.dart';
import '../../domain/entities/patient_details.dart';
import '../../domain/usecases/manage_profile_photo.dart';
import '../../domain/usecases/update_patient_details.dart';

/// Presentation state for editing My Profile.
class EditProfileController extends ChangeNotifier {
  EditProfileController(
    this._updatePatientDetails, {
    this.managePhoto,
    this.picker,
  });

  final UpdatePatientDetails _updatePatientDetails;

  /// The photo is changed here, and only here. It saves the moment it is
  /// picked, apart from Save Changes: a photo is not a form field to forget.
  final ManageProfilePhoto? managePhoto;
  final ProfilePhotoPicker? picker;

  String? _avatarUrl;
  String? get avatarUrl => _avatarUrl;

  late String initials;

  bool _isSavingPhoto = false;
  bool get isSavingPhoto => _isSavingPhoto;

  bool get canChangePhoto => managePhoto != null && picker != null;

  /// True once the photo was changed or removed, so the profile re-reads.
  bool _photoChanged = false;
  bool get photoChanged => _photoChanged;

  late PatientDetails _details;
  PatientDetails get details => _details;

  /// The values the form opened with, so Save can be disabled until something
  /// actually changes.
  late PatientDetails _original;

  /// The phone number, shown but not editable — it is the verified identity.
  late String phoneNumber;

  bool _isSaving = false;
  bool get isSaving => _isSaving;

  /// Errors appear only after a failed save attempt, so the form does not
  /// scold someone who is still typing their name.
  bool _showErrors = false;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  /// The record as the server stored it, after a successful [save]. Null
  /// before one, and when the backend answered without the record.
  PatientAccount? _savedAccount;
  PatientAccount? get savedAccount => _savedAccount;

  void start(PatientAccount account) {
    _details = PatientDetails.from(account);
    _original = _details;
    phoneNumber = account.phoneNumber;
    _avatarUrl = account.avatarUrl;
    initials = account.initials;
  }

  /// Picks a photo and uploads it. Answers with what went wrong, or null —
  /// a cancelled picker included, which is not an error.
  Future<String?> changePhoto(PhotoSource source) async {
    final picker = this.picker;
    final manage = managePhoto;
    if (_isSavingPhoto || picker == null || manage == null) return null;

    final PickedPhoto? picked;
    try {
      picked = await picker.pick(source);
    } catch (_) {
      // The plugin refusing — a denied camera permission is the usual cause.
      return 'Could not open that. Check the app has permission and try again.';
    }
    if (picked == null) return null;

    return _savePhoto(() async {
      final path = await manage.upload(picked!.localPath);
      // The path is the same for every photo; the version is what tells
      // `RemoteAvatar` to fetch the new one.
      _avatarUrl = path == null
          ? null
          : '$path?v=${DateTime.now().millisecondsSinceEpoch}';
    });
  }

  Future<String?> removePhoto() async {
    final manage = managePhoto;
    if (_isSavingPhoto || manage == null || _avatarUrl == null) return null;

    return _savePhoto(() async {
      await manage.remove();
      _avatarUrl = null;
    });
  }

  Future<String?> _savePhoto(Future<void> Function() save) async {
    _isSavingPhoto = true;
    notifyListeners();

    try {
      await save();
      _photoChanged = true;
      return null;
    } on Failure catch (failure) {
      return failure.message;
    } catch (_) {
      return const Failure.unexpected().message;
    } finally {
      _isSavingPhoto = false;
      notifyListeners();
    }
  }

  String? get nameError =>
      _showErrors && !_details.hasValidName ? 'Enter your full name.' : null;

  String? get emailError => _showErrors && !_details.hasValidEmail
      ? 'Enter a valid email address.'
      : null;

  String? get dateOfBirthError =>
      _showErrors && !_details.isValidDateOfBirth(DateTime.now())
      ? 'Enter a real date of birth.'
      : null;

  bool get hasChanges =>
      _details.fullName != _original.fullName ||
      _details.email != _original.email ||
      _details.dateOfBirth != _original.dateOfBirth ||
      _details.gender != _original.gender ||
      _details.bloodGroup != _original.bloodGroup;

  bool get canSave => hasChanges && !_isSaving;

  void changeFullName(String value) =>
      _update(_details.copyWith(fullName: value));

  void changeEmail(String value) => _update(_details.copyWith(email: value));

  void changeDateOfBirth(DateTime? value) => _update(
    value == null
        ? _details.copyWith(clearDateOfBirth: true)
        : _details.copyWith(dateOfBirth: value),
  );

  void changeGender(Gender? value) => _update(_details.copyWith(gender: value));

  void changeBloodGroup(BloodGroup? value) =>
      _update(_details.copyWith(bloodGroup: value));

  /// True when the edits were stored and the screen should close.
  Future<bool> save() async {
    if (_isSaving) return false;

    _showErrors = true;
    if (!_details.isComplete(DateTime.now())) {
      notifyListeners();
      return false;
    }

    _isSaving = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _savedAccount = await _updatePatientDetails(_details);
      _original = _details;
      return true;
    } on Failure catch (failure) {
      _errorMessage = failure.message;
      return false;
    } catch (_) {
      _errorMessage = const Failure.unexpected().message;
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  void _update(PatientDetails next) {
    _details = next;
    _errorMessage = null;
    notifyListeners();
  }
}
