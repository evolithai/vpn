import 'dart:io';

import 'package:evolith_vpn/app_settings.dart';
import 'package:evolith_vpn/l10n/app_localizations.dart';
import 'package:evolith_vpn/ui/mode_pages.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('AppSettings persists engineMode between evolith and electron', () async {
    final dir = await Directory.systemTemp.createTemp('evolith_engine_mode_');
    addTearDown(() => dir.delete(recursive: true));

    final s1 = await AppSettings.load(dir.path);
    expect(s1.engineMode, EngineMode.evolith);

    s1.update(engineMode: EngineMode.electron);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    final s2 = await AppSettings.load(dir.path);
    expect(s2.engineMode, EngineMode.electron);
  });

  testWidgets('EngineModeSelector switches mode and shows Persian label', (
    tester,
  ) async {
    final settings = AppSettings();
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fa'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Scaffold(
          body: ListenableBuilder(
            listenable: settings,
            builder: (context, _) => EngineModeSelector(settings: settings),
          ),
        ),
      ),
    );

    expect(find.text('ایولیت'), findsOneWidget);
    expect(find.text('الکترون'), findsOneWidget);

    await tester.tap(find.text('الکترون'));
    await tester.pumpAndSettle();

    expect(settings.engineMode, EngineMode.electron);
  });
}
