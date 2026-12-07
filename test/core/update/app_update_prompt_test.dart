import 'package:consultation_app/core/di/injector.dart';
import 'package:consultation_app/core/di/service_locator.dart';
import 'package:consultation_app/core/responsive/app_sizing.dart';
import 'package:consultation_app/core/update/app_update_controller.dart';
import 'package:consultation_app/core/update/app_update_prompt.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<AppUpdateController> _pumpCard(WidgetTester tester) async {
  final controller = sl<AppUpdateController>();
  await tester.pumpWidget(
    const MaterialApp(
      home: AppSizingScope(child: Scaffold(body: AppUpdateCard())),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

void main() {
  setUp(() {
    sl.reset();
    configureDependencies();
  });

  testWidgets('the profile card is absent with no update', (tester) async {
    await _pumpCard(tester);
    expect(find.text('A new version is ready'), findsNothing);
  });

  testWidgets('the card fills to 100% and says it is restarting', (
    tester,
  ) async {
    final controller = await _pumpCard(tester);

    controller.debugSet(AppUpdatePhase.available);
    await tester.pumpAndSettle();
    expect(find.text('A new version is ready'), findsOneWidget);
    expect(find.text('Update'), findsOneWidget);

    controller.debugSet(AppUpdatePhase.downloading, progress: 0.42);
    await tester.pumpAndSettle();
    expect(find.text('42%'), findsOneWidget);
    expect(find.text('Update'), findsNothing);

    controller.debugSet(AppUpdatePhase.installing, progress: 1);
    await tester.pumpAndSettle();
    expect(find.text('100%'), findsOneWidget);
    expect(find.text('Restarting the app…'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a flexible update can be put off with Not now', (tester) async {
    final controller = sl<AppUpdateController>()
      ..debugSet(
        AppUpdatePhase.available,
        versionName: '1.0.21',
        currentVersionName: '1.0.20',
      );

    await tester.pumpWidget(
      MaterialApp(
        // Above the navigator, as the app does, so the sheet's route sees it.
        builder: (context, child) => AppSizingScope(child: child!),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => AppUpdateSheet.show(context),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('A new version is ready'), findsOneWidget);
    expect(find.text('1.0.20'), findsOneWidget);
    expect(find.text('1.0.21'), findsOneWidget);

    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();
    expect(find.text('A new version is ready'), findsNothing);
    expect(controller.isDismissed, isTrue);
  });

  testWidgets('an immediate update covers the whole app until it is taken', (
    tester,
  ) async {
    final controller = sl<AppUpdateController>();
    var tapped = 0;

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) =>
            AppSizingScope(child: AppUpdateGate(child: child!)),
        home: Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => tapped++,
              child: const Text('underneath'),
            ),
          ),
        ),
      ),
    );

    // Flexible: nothing in the way.
    controller.debugSet(AppUpdatePhase.available);
    await tester.pumpAndSettle();
    expect(find.text('Update to continue'), findsNothing);
    await tester.tap(find.text('underneath'));
    expect(tapped, 1);

    // Immediate: the gate, with no way past it but the update.
    controller.debugSet(AppUpdatePhase.available, required: true);
    await tester.pumpAndSettle();
    expect(find.text('Update to continue'), findsOneWidget);
    expect(find.text('Update now'), findsOneWidget);
    expect(find.text('Not now'), findsNothing);
    expect(find.text('Later'), findsNothing);
    await tester.tap(find.text('underneath'), warnIfMissed: false);
    expect(tapped, 1);

    // Gone once there is no update left to take.
    controller.debugSet(AppUpdatePhase.none);
    await tester.pumpAndSettle();
    expect(find.text('Update to continue'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the gate waits while a call is in progress', (tester) async {
    final controller = sl<AppUpdateController>();
    final inCall = ValueNotifier(true);

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => AppSizingScope(
          child: AppUpdateGate(
            deferWhile: () => inCall.value,
            deferChanges: inCall,
            child: child!,
          ),
        ),
        home: const Scaffold(body: Text('call')),
      ),
    );

    controller.debugSet(AppUpdatePhase.available, required: true);
    await tester.pumpAndSettle();
    expect(find.text('Update to continue'), findsNothing);

    inCall.value = false;
    await tester.pumpAndSettle();
    expect(find.text('Update to continue'), findsOneWidget);
  });
}
