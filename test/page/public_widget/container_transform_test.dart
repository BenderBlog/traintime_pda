// Copyright 2026 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0

import 'package:based_split_view/based_split_view.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:watermeter/page/homepage/home_card_padding.dart';
import 'package:watermeter/page/public_widget/container_transform.dart';
import 'package:watermeter/routing/routes.dart';

void main() {
  testWidgets('settled detail suspends home tickers until return', (
    tester,
  ) async {
    final navigator = GlobalKey<NavigatorState>();
    final home = GlobalKey();
    await _mountHome(tester, navigator, home);
    _pushDetail(navigator);
    await tester.pumpAndSettle();

    expect(TickerMode.valuesOf(home.currentContext!).enabled, isFalse);

    navigator.currentState!.pop();
    await tester.pumpAndSettle();
    expect(TickerMode.valuesOf(home.currentContext!).enabled, isTrue);
  });

  testWidgets('two-pane layout displays home at its original width', (
    tester,
  ) async {
    final navigator = GlobalKey<NavigatorState>();
    final home = GlobalKey();
    await _mountHome(tester, navigator, home);
    _pushDetail(navigator);
    await tester.pumpAndSettle();

    await tester.binding.setSurfaceSize(const Size(820, 700));
    await tester.pumpAndSettle();

    final homeBox = home.currentContext!.findRenderObject()! as RenderBox;
    expect(homeBox.localToGlobal(Offset.zero), Offset.zero);
    expect(homeBox.localToGlobal(Offset(homeBox.size.width, 0)).dx, 364);
      expect(TickerMode.valuesOf(home.currentContext!).enabled, isTrue);
  });

  testWidgets('replacing a resized detail leaves home interactive', (
    tester,
  ) async {
    final navigator = GlobalKey<NavigatorState>();
    final home = GlobalKey();
    await _mountHome(tester, navigator, home);
    _pushDetail(navigator);
    await tester.pumpAndSettle();
    await tester.binding.setSurfaceSize(const Size(820, 700));
    await tester.pumpAndSettle();

    navigator.currentState!.pushAndRemoveUntil<void>(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('Second detail')),
      ),
      (route) => route.isFirst && route.isActive,
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Second detail'), findsOneWidget);
    expect(TickerMode.valuesOf(home.currentContext!).enabled, isTrue);
  });

  testWidgets('resizing preserves detail state and clears the original morph', (
    tester,
  ) async {
    final navigator = GlobalKey<NavigatorState>();
    final home = GlobalKey();
    await _mountHome(tester, navigator, home);
    navigator.currentState!.push(
      containerTransformRoute<void>(
        fromRect: const Rect.fromLTWH(30, 70, 160, 80),
        builder: (_) => Scaffold(
          body: FormField<int>(
            initialValue: 0,
            builder: (state) => TextButton(
              onPressed: () => state.didChange(state.value! + 1),
              child: Text('Value: ${state.value}'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Value: 0'));
    await tester.pump();

    await tester.binding.setSurfaceSize(const Size(820, 700));
    await tester.pumpAndSettle();
    expect(find.text('Value: 1'), findsOneWidget);

    await tester.binding.setSurfaceSize(const Size(420, 700));
    await tester.pumpAndSettle();
    expect(find.text('Value: 1'), findsOneWidget);
    navigator.currentState!.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final homeBox = home.currentContext!.findRenderObject()! as RenderBox;
    expect(homeBox.localToGlobal(Offset.zero), Offset.zero);
    await tester.pumpAndSettle();
  });

  testWidgets('detail actions are enabled only after the morph settles', (
    tester,
  ) async {
    final navigator = GlobalKey<NavigatorState>();
    await _mountHome(tester, navigator, GlobalKey());
    var taps = 0;
    navigator.currentState!.push(
      containerTransformRoute<void>(
        fromRect: const Rect.fromLTWH(30, 70, 160, 80),
        builder: (_) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => taps++,
              child: const Text('Detail action'),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 180));

    await tester.tap(find.text('Detail action'), warnIfMissed: false);
    expect(taps, 0);

    await tester.pumpAndSettle();
    await tester.tap(find.text('Detail action'));
    expect(taps, 1);
  });

  testWidgets('refreshing a pressed card keeps the pending navigation', (
    tester,
  ) async {
    final refresh = ValueNotifier<int>(0);
    addTearDown(refresh.dispose);
    final taps = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ValueListenableBuilder(
            valueListenable: refresh,
            builder: (context, value, _) =>
                Text('Open detail ($value)').withHomeCardStyle(
                  context,
                  enableContainerTransform: true,
                  onPressed: () => taps.add(value),
                ),
          ),
        ),
      ),
    );
    _cardBoundary(tester).markNeedsPaint();
    await tester.tap(find.text('Open detail (0)'));
    expect(taps, isEmpty);

    refresh.value++;
    await tester.pump();
    await tester.pumpAndSettle();
    expect(taps, [1]);
  });

  testWidgets('iOS starts the native route without waiting for a screenshot', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(420, 700));
    final navigator = GlobalKey<NavigatorState>();
    Route<void>? route;
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        home: Scaffold(
          body: Builder(
            builder: (context) => const Text('Open detail').withHomeCardStyle(
              context,
              enableContainerTransform: true,
              onPressed: () {
                route = Routes.routeFor<void>(
                  const Scaffold(body: Text('iOS detail')),
                );
                navigator.currentState!.push(route!);
              },
            ),
          ),
        ),
      ),
    );

    _cardBoundary(tester).markNeedsPaint();
    await tester.tap(find.text('Open detail'));

    expect(route, isA<MaterialPageRoute<void>>());
    await tester.pumpAndSettle();
    expect((route! as MaterialPageRoute<void>).popGestureEnabled, isTrue);
    await tester.dragFrom(const Offset(1, 350), const Offset(350, 0));
    await tester.pumpAndSettle();
    expect(find.text('Open detail'), findsOneWidget);
  }, variant: const TargetPlatformVariant({TargetPlatform.iOS}));
}

RenderRepaintBoundary _cardBoundary(WidgetTester tester) =>
    tester.renderObject<RenderRepaintBoundary>(
      find.byWidgetPredicate(
        (widget) => widget is RepaintBoundary && widget.child is OutlinedButton,
      ),
    );

Future<void> _mountHome(
  WidgetTester tester,
  GlobalKey<NavigatorState> navigator,
  GlobalKey home,
) async {
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.binding.setSurfaceSize(const Size(420, 700));
  final splitView = BasedSplitView(
    navigatorKey: navigator,
    leftWidget: ContainerTransformSink(
      key: GlobalKey(),
      child: SizedBox.expand(
        child: ColoredBox(key: home, color: Colors.white),
      ),
    ),
    rightPlaceholder: const SizedBox.shrink(),
  );
  await tester.pumpWidget(
    MaterialApp(
      home: ContainerTransformLayout(
        breakpoint: splitView.breakPoint,
        child: splitView,
      ),
    ),
  );
}

void _pushDetail(GlobalKey<NavigatorState> navigator) {
  navigator.currentState!.push(
    containerTransformRoute<void>(
      fromRect: const Rect.fromLTWH(30, 70, 160, 80),
      builder: (_) => const Scaffold(body: Text('Detail')),
    ),
  );
}
