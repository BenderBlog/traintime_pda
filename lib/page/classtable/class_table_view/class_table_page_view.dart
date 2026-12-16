// Copyright 2026 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0

// The horizontal week pager of the class table.

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// A [PageView] for the week pages that never drops a quick swipe.
///
/// The stock page physics only looks at where the pages are when the finger lifts, so flinging
/// again while the last swipe is still settling lands on the page it was already heading to, and
/// the new swipe is lost. This pager remembers the page a drag started from and judges a fling by
/// its direction from there. See [classTablePageTarget] for the rules.
class ClassTablePageView extends StatefulWidget {
  const ClassTablePageView({
    super.key,
    required this.controller,
    required this.itemCount,
    required this.itemBuilder,
    this.onPageChanged,
  });

  final PageController controller;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final ValueChanged<int>? onPageChanged;

  @override
  State<ClassTablePageView> createState() => _ClassTablePageViewState();
}

class _ClassTablePageViewState extends State<ClassTablePageView> {
  final _PageDragTracker _tracker = _PageDragTracker();
  late final _ClassTablePagePhysics _physics = _ClassTablePagePhysics(_tracker);

  bool _onScroll(ScrollNotification notification) {
    final metrics = notification.metrics;
    if (notification.depth != 0 ||
        metrics.axis != Axis.horizontal ||
        !metrics.hasPixels ||
        metrics.viewportDimension <= 0) {
      return false;
    }
    final double page = metrics.pixels / metrics.viewportDimension;
    if (notification is ScrollStartNotification &&
        notification.dragDetails != null) {
      _tracker.dragStarted(page);
    } else if (notification is ScrollEndNotification) {
      _tracker.scrollEnded(page);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: PageView.builder(
        controller: widget.controller,
        // With snapping on, PageView puts the stock PageScrollPhysics in front of ours.
        pageSnapping: false,
        physics: _physics,
        allowImplicitScrolling: true,
        onPageChanged: widget.onPageChanged,
        itemCount: widget.itemCount,
        itemBuilder: widget.itemBuilder,
      ),
    );
  }
}

/// The page a swipe settles on.
///
/// [page] is where the pages are when the finger lifts, [dragStartPage] where they were when it
/// touched down, and [anchorPage] the whole page that drag counts from.
///
/// - A fling past [minFlingVelocity] turns to the next page from [anchorPage] in its direction,
///   or further if the drag itself already went past that page.
/// - A fling against the drag (drag forward, flick back) cancels and returns to [anchorPage].
/// - Anything slower settles on the nearest page.
@visibleForTesting
int classTablePageTarget({
  required double page,
  required double velocity,
  required double minFlingVelocity,
  double? dragStartPage,
  int? anchorPage,
}) {
  final int anchor = anchorPage ?? page.round();
  final double dragged = page - (dragStartPage ?? anchor.toDouble());
  if (velocity > minFlingVelocity) {
    return dragged < 0 ? anchor : math.max(anchor + 1, page.ceil());
  }
  if (velocity < -minFlingVelocity) {
    return dragged > 0 ? anchor : math.min(anchor - 1, page.floor());
  }
  return page.round();
}

/// Remembers where the current drag started and where the last settle is heading.
class _PageDragTracker {
  double? _dragStartPage;
  int? _anchorPage;
  int? _settleTarget;

  void dragStarted(double page) {
    _dragStartPage = page;
    final int? target = _settleTarget;
    // Caught while still settling: count from the page it was heading to, so that a second swipe
    // goes one page further instead of being absorbed by the first.
    _anchorPage = target != null && (target - page).abs() < 1
        ? target
        : page.round();
  }

  /// Hands the drag over to the settle that follows it. Read once per drag.
  (double?, int?) takeDrag() {
    final drag = (_dragStartPage, _anchorPage);
    _dragStartPage = null;
    _anchorPage = null;
    return drag;
  }

  void settlingTo(int? page) => _settleTarget = page;

  void scrollEnded(double page) {
    // Touching down mid-settle also ends a scroll, at a fractional page, right before the new
    // drag starts. Only a stop on a whole page means the settle is really over.
    if ((page - page.round()).abs() <= 0.001) {
      _dragStartPage = null;
      _anchorPage = null;
      _settleTarget = null;
    }
  }
}

class _ClassTablePagePhysics extends ScrollPhysics {
  const _ClassTablePagePhysics(this.tracker, {super.parent});

  final _PageDragTracker tracker;

  /// In logical pixels per second; lower than Flutter's default so a light flick still turns.
  static const double _flingVelocity = 250;

  @override
  _ClassTablePagePhysics applyTo(ScrollPhysics? ancestor) =>
      _ClassTablePagePhysics(tracker, parent: buildParent(ancestor));

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    final bool outOfRange =
        (velocity <= 0 && position.pixels <= position.minScrollExtent) ||
        (velocity >= 0 && position.pixels >= position.maxScrollExtent);
    if (outOfRange || position.viewportDimension <= 0) {
      tracker.settlingTo(null);
      return super.createBallisticSimulation(position, velocity);
    }

    final double width = position.viewportDimension;
    final (double? dragStartPage, int? anchorPage) = tracker.takeDrag();
    final int target = classTablePageTarget(
      page: position.pixels / width,
      velocity: velocity,
      minFlingVelocity: _flingVelocity,
      dragStartPage: dragStartPage,
      anchorPage: anchorPage,
    );
    final double targetPixels = (target * width).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );

    if ((targetPixels - position.pixels).abs() <= precisionErrorTolerance) {
      tracker.settlingTo(null);
      return null;
    }
    tracker.settlingTo((targetPixels / width).round());
    return ScrollSpringSimulation(
      spring,
      position.pixels,
      targetPixels,
      velocity,
      tolerance: toleranceFor(position),
    );
  }
}
