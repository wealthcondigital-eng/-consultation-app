import 'package:consultation_app/core/update/app_update_controller.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Play's answer to `check`, as the Android bridge would give it.
void _playOffers(int versionCode, {bool immediateAllowed = true}) {
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  messenger.setMockMethodCallHandler(
    const MethodChannel('consult/app_update'),
    (call) async => call.method == 'check'
        ? {
            'available': true,
            'priority': 0,
            'immediateAllowed': immediateAllowed,
            'availableVersionCode': versionCode,
            'downloaded': false,
          }
        : null,
  );
  messenger.setMockStreamHandler(
    const EventChannel('consult/app_update/events'),
    MockStreamHandler.inline(onListen: (_, _) {}),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('names the version and its notes when they match Play', () async {
    _playOffers(18);
    final controller = AppUpdateController(
      supported: true,
      latestRelease: (_) async => {
        'release': {
          'versionCode': 18,
          'versionName': '1.0.18',
          'releaseNotes': '• Faster booking\n\n- New colours',
        },
      },
    );

    await controller.check();

    expect(controller.phase, AppUpdatePhase.available);
    expect(controller.versionName, '1.0.18');
    expect(controller.releaseNotes, ['Faster booking', 'New colours']);
  });

  test('ignores notes written for a different build', () async {
    _playOffers(18);
    final controller = AppUpdateController(
      supported: true,
      latestRelease: (_) async => {
        'release': {
          'versionCode': 17,
          'versionName': '1.0.17',
          'releaseNotes': 'Old notes',
        },
      },
    );

    await controller.check();

    expect(controller.versionName, isNull);
    expect(controller.releaseNotes, isEmpty);
  });

  test(
    'offers once per version, and again after an update notification',
    () async {
      _playOffers(18);
      final controller = AppUpdateController(supported: true);

      await controller.check();
      expect(controller.claimPrompt(), isTrue);
      expect(controller.claimPrompt(), isFalse);

      controller.dismiss();
      expect(controller.isDismissed, isTrue);

      // Coming back to the app moments later asks nobody anything.
      await controller.recheck();
      expect(controller.claimPrompt(), isFalse);

      // A "new version" notification forces it, and Later no longer holds.
      await controller.recheck(force: true);
      expect(controller.isDismissed, isFalse);
      expect(controller.claimPrompt(), isTrue);
    },
  );

  test('a newer build gets its own offer in the same session', () async {
    _playOffers(18);
    final controller = AppUpdateController(supported: true);

    await controller.check();
    expect(controller.claimPrompt(), isTrue);

    _playOffers(19);
    await controller.recheck(force: true);
    expect(controller.claimPrompt(), isTrue);
  });

  group('immediate or flexible, as the server says', () {
    late List<int?> askedFor;
    late List<Object?> started;

    AppUpdateController controllerWith(String requiredMode) {
      askedFor = [];
      started = [];
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        const MethodChannel('consult/app_update'),
        (call) async {
          if (call.method == 'start') {
            started.add((call.arguments as Map)['immediate']);
            return true;
          }
          return call.method == 'check'
              ? {
                  'available': true,
                  'priority': 0,
                  'immediateAllowed': true,
                  'availableVersionCode': 22,
                  'downloaded': false,
                }
              : null;
        },
      );
      return AppUpdateController(
        supported: true,
        currentBuild: () async => (20, '1.0.20'),
        latestRelease: (current) async {
          askedFor.add(current);
          return {
            'release': {
              'versionCode': 22,
              'versionName': '1.0.22',
              'releaseNotes': '',
              'updateMode': 'flexible',
              'requiredMode': requiredMode,
            },
          };
        },
      );
    }

    test('immediate blocks: no Later, and Play\'s full-screen flow', () async {
      final controller = controllerWith('immediate');
      await controller.check();

      expect(askedFor, [20]);
      expect(controller.isRequired, isTrue);
      expect(controller.currentVersionName, '1.0.20');

      controller.dismiss();
      expect(controller.isDismissed, isFalse);

      await controller.start();
      expect(started, [true]);
    });

    test('flexible can be put off, and downloads in the background', () async {
      final controller = controllerWith('flexible');
      await controller.check();

      expect(controller.isRequired, isFalse);
      controller.dismiss();
      expect(controller.isDismissed, isTrue);

      await controller.start();
      expect(started, [false]);
    });

    test(
      'switching back to flexible frees the app on the next check',
      () async {
        final controller = controllerWith('immediate');
        await controller.check();
        expect(controller.isRequired, isTrue);

        final flexible = controllerWith('flexible');
        await flexible.check();
        expect(flexible.isRequired, isFalse);
      },
    );
  });
}
