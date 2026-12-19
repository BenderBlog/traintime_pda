// Copyright 2026 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:watermeter/generated/translations.g.dart';
import 'package:watermeter/page/homepage/toolbox/sport_card.dart';
import 'package:watermeter/page/public_widget/container_transform.dart';
import 'package:watermeter/page/public_widget/setting/setting_edit_sheet.dart';
import 'package:watermeter/repository/preference.dart' as preference;
import 'package:watermeter/routing/routes.dart';

const _testPassword = 'widget-test-password';
final _sportButton = find.descendant(
  of: find.byType(SportCard),
  matching: find.byType(OutlinedButton),
);
final _passwordSheet = find.byType(SettingTextEditSheet);

void main() {
  testWidgets('sport opens with a morph when its password is saved', (
    tester,
  ) async {
    final observer = await _mountSportCard(tester, password: _testPassword);

    await tester.tap(_sportButton);
    await tester.pumpAndSettle();

    expect(_passwordSheet, findsNothing);
    _expectSportMorph(observer);
  });

  testWidgets('sport opens with a morph after saving its first password', (
    tester,
  ) async {
    final observer = await _mountSportCard(tester);

    await tester.tap(_sportButton);
    await tester.pumpAndSettle();
    expect(_passwordSheet, findsOneWidget);
    expect(observer.sportRoutes, isEmpty);

    await tester.enterText(find.byType(TextField), _testPassword);
    await tester.tap(
      find.descendant(of: _passwordSheet, matching: find.byType(FilledButton)),
    );
    await tester.pumpAndSettle();

    expect(_passwordSheet, findsNothing);
    expect(
      preference.getString(preference.Preference.sportPassword),
      _testPassword,
    );
    _expectSportMorph(observer);
    expect(observer.passwordSheetMountedAtSportPush, isFalse);
  });

  testWidgets('canceling the sport password sheet leaves the card open', (
    tester,
  ) async {
    final observer = await _mountSportCard(tester);

    await tester.tap(_sportButton);
    await tester.pumpAndSettle();
    expect(_passwordSheet, findsOneWidget);

    await tester.tap(
      find.descendant(of: _passwordSheet, matching: find.byType(TextButton)),
    );
    await tester.pumpAndSettle();

    expect(_passwordSheet, findsNothing);
    expect(_sportButton, findsOneWidget);
    expect(observer.sportRoutes, isEmpty);
    expect(preference.getString(preference.Preference.sportPassword), isEmpty);
  });
}

Future<_SportRouteObserver> _mountSportCard(
  WidgetTester tester, {
  String? password,
}) async {
  final previousPreferences = SharedPreferencesAsyncPlatform.instance;
  SharedPreferencesAsyncPlatform.instance =
      InMemorySharedPreferencesAsync.withData({
        preference.Preference.sportPassword.key: ?password,
      });
  addTearDown(
    () => SharedPreferencesAsyncPlatform.instance = previousPreferences,
  );
  preference.prefs = await SharedPreferencesWithCache.create(
    cacheOptions: const SharedPreferencesWithCacheOptions(),
  );
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.binding.setSurfaceSize(const Size(420, 700));

  final observer = _SportRouteObserver();
  await tester.pumpWidget(
    TranslationProvider(
      child: MaterialApp(
        home: ContainerTransformLayout(
          breakpoint: 729,
          child: Navigator(
            key: preference.splitViewKey,
            observers: [observer],
            onGenerateRoute: (_) => MaterialPageRoute<void>(
              builder: (_) => const Scaffold(
                body: Center(
                  child: SizedBox(width: 150, height: 90, child: SportCard()),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  return observer;
}

void _expectSportMorph(_SportRouteObserver observer) {
  expect(observer.sportRoutes, hasLength(1));
  expect(
    observer.sportRoutes.single,
    isA<PageRouteBuilder<dynamic>>().having(
      (route) => route.transitionDuration,
      'transitionDuration',
      containerTransformForwardDuration,
    ),
  );
}

class _SportRouteObserver extends NavigatorObserver {
  final sportRoutes = <Route<dynamic>>[];
  bool? passwordSheetMountedAtSportPush;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route.settings.name != Routes.sport) return;
    sportRoutes.add(route);
    passwordSheetMountedAtSportPush = find
        .byType(SettingTextEditSheet, skipOffstage: false)
        .evaluate()
        .isNotEmpty;
    // Record the real route selection before its network-backed page builds.
    final owner = navigator!;
    scheduleMicrotask(() => owner.removeRoute(route));
  }
}
