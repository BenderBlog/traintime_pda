// Copyright 2026 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0

// The class table sheet: the static time line and date row, plus the week pages.

import 'package:flutter/material.dart';
import 'package:watermeter/page/classtable/class_table_view/class_table_page_view.dart';
import 'package:watermeter/page/classtable/class_table_view/class_table_time_column_layout.dart';
import 'package:watermeter/page/classtable/class_table_view/class_table_time_line.dart';
import 'package:watermeter/page/classtable/class_table_view/class_table_view.dart';
import 'package:watermeter/page/classtable/class_table_view/classtable_date_row.dart';
import 'package:watermeter/page/classtable/class_table_view/current_time_indicator.dart';
import 'package:watermeter/page/classtable/model/classtable_constant.dart';
import 'package:watermeter/page/classtable/model/classtable_widget_state.dart';
import 'package:watermeter/page/classtable/classtable_scope.dart';

/// The class table sheet.
///
/// The time line and the date row live here rather than inside a week page, so that they stay still
/// while the weeks page horizontally. The vertical scroll is owned here too, which is both what
/// keeps the time line moving with the grid and what makes the scroll position survive a week
/// change: before, every week page had its own scrollable, so the position was lost on every swipe.
class ClassTableSheet extends StatefulWidget {
  const ClassTableSheet({
    super.key,
    required this.singleIndex,
    this.pageControl,
    this.semesterLength = 1,
    this.onPageChanged,
    this.enableVerticalScrolling = true,
    this.verticalPhysics,
    this.bottomClearance = 0,
  });

  /// The week shown when [pageControl] is null.
  final int singleIndex;

  /// When set, the sheet pages horizontally between weeks.
  final PageController? pageControl;
  final int semesterLength;
  final ValueChanged<int>? onPageChanged;
  final bool enableVerticalScrolling;

  /// Null uses the platform's default vertical scroll physics.
  final ScrollPhysics? verticalPhysics;

  /// The room kept after the last period, for the bottom of the display.
  ///
  /// It is a blank stretch at the end of the time line rather than a padding around the sheet: the
  /// table stays borderless and reaches the edges, and the last period simply has that much empty
  /// room after it. Scrolled all the way down, the room is what holds the last time, the last class
  /// card and the current time indicator clear of the navigation bar and of the rounded corners of
  /// the screen, which curve inwards over exactly this much at the very bottom.
  final double bottomClearance;

  @override
  State<ClassTableSheet> createState() => _ClassTableSheetState();
}

class _ClassTableSheetState extends State<ClassTableSheet> {
  /// The floating date row, measured so the sheet can reserve its height and indicator clearance.
  ///
  /// Measuring beats a constant because the row grows with the system font scale, and the
  /// reservation is what keeps the grid aligned under the row at rest.
  final GlobalKey _dateRowKey = GlobalKey();
  double _dateRowHeight = 0;

  double get _timeIndicatorTopClearance {
    /// Reserve for the largest indicator (with its mini clock label) in either mode. Keeping this
    /// independent of the indicator switches prevents toggling either the line or its label from
    /// changing the scrollable table's height or shifting the time axis.
    final double clearance = CurrentTimeIndicatorConfig.labelHeight / 2 - 3;
    return clearance > 0 ? clearance : 0;
  }

  void _measureDateRow(Duration _) {
    if (!mounted) return;
    final RenderBox? box =
        _dateRowKey.currentContext?.findRenderObject() as RenderBox?;
    final double height = box?.size.height ?? 0;
    if (height <= 0) {
      // Not laid out yet. Retry, otherwise the row would never reserve its room and the grid would
      // stay hidden underneath it.
      WidgetsBinding.instance.addPostFrameCallback(_measureDateRow);
      return;
    }
    if ((height - _dateRowHeight).abs() > 0.5) {
      setState(() {
        _dateRowHeight = height;
      });
    }
  }

  DateTime _firstDayOfWeek(int index) {
    final state = ClasstableScope.of(context);
    return state.startDay
        .add(Duration(days: 7 * state.offset))
        .add(Duration(days: 7 * index));
  }

  @override
  Widget build(BuildContext context) {
    /// The date row must be laid out once before its height is known; the sheet then reserves
    /// exactly that much room so the grid still starts right below it at rest.
    if (_dateRowHeight == 0) {
      WidgetsBinding.instance.addPostFrameCallback(_measureDateRow);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final double timeIndicatorTopClearance = _timeIndicatorTopClearance;
        final double topGap = _dateRowHeight + timeIndicatorTopClearance;
        final double available = widget.enableVerticalScrolling
            ? constraints.maxHeight -
                  topGap -
                  classTableSheetEndGap -
                  widget.bottomClearance +
                  midRowHeight
            : classTableHeightReference;

        /// Measured once and handed down, so the time line, the grid and the floating indicators
        /// cannot drift apart: the column is as wide as its widest label needs, and a block is never
        /// shorter than the labels stacked inside it.
        final ClassTableTimeColumnLayout timeColumnLayout =
            ClassTableTimeColumnLayout.of(context);
        final double timeColumnWidth = timeColumnLayout.width;
        final double blockUnit = classTableBlockUnit(
          available,
          minimumUnit: timeColumnLayout.minimumBlockHeight,
        );

        /// The room the last period still needs below itself: the rounded corner of the sheet
        /// reaches in at the bottom, and without it the end of the 11th class is cut off at the
        /// very end of the scroll. [ClassTableSheet.bottomClearance] adds the room the bottom of the
        /// display itself needs, which is what keeps the last time and the current time indicator
        /// clear of the navigation bar and of the screen's own rounded corners.
        ///
        final double gridHeight =
            61 * blockUnit + classTableSheetEndGap + widget.bottomClearance;

        final Widget content = Stack(
          fit: StackFit.expand,
          children: [
            // Avoid Android's overscroll stretch so the blur stays visible.
            ScrollConfiguration(
              behavior: ScrollConfiguration.of(
                context,
              ).copyWith(overscroll: false),
              child: SingleChildScrollView(
                primary: false,
                physics: widget.enableVerticalScrolling
                    ? widget.verticalPhysics
                    : const NeverScrollableScrollPhysics(),
                child: Column(
                  children: [
                    /// Room for the floating date row and the top of the time-indicator capsule.
                    SizedBox(height: topGap),

                    SizedBox(
                      height: gridHeight,
                      child: Stack(
                        // The top-aligned indicator can overflow; the date row remains above it.
                        clipBehavior: Clip.none,
                        children: [
                          /// The classes, below everything else, so a card sliding in from the
                          /// next week passes behind the time line rather than over it.
                          _pages(
                            timeColumnWidth,
                            blockUnit,
                            constraints.maxWidth,
                          ),

                          /// Laid out once for the whole table, so it does not page with the weeks.
                          ClassTableTimeLine(
                            timeColumnWidth: timeColumnWidth,
                            blockUnit: blockUnit,
                          ),

                          /// The current-time indicator (time buoy + horizontal line) as a connected whole.
                          Positioned.fill(
                            child: _CurrentTimeIndicatorLayer(
                              pageControl: widget.pageControl,
                              singleIndex: widget.singleIndex,
                              timeColumnWidth: timeColumnWidth,
                              blockUnit: blockUnit,
                              maxWidth: constraints.maxWidth,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            /// The date row floats above the sheet and is never clipped, so scrolled content passes
            /// behind it rather than being truncated by it.
            ///
            /// Positioned rather than Align on purpose: a StackFit.expand Stack hands a
            /// non-positioned child a tight, finite height, and the row's own `Center` and
            /// space-between `Column` would then expand to fill the whole table. Leaving the height
            /// unbounded keeps it content-sized.
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              child: NotificationListener<SizeChangedLayoutNotification>(
                onNotification: (_) {
                  WidgetsBinding.instance.addPostFrameCallback(
                    _measureDateRow,
                  );
                  return false;
                },
                child: SizeChangedLayoutNotifier(
                  child: ClassTableDateRow(
                    key: _dateRowKey,
                    index: widget.singleIndex,
                    firstDayOfWeek: _firstDayOfWeek,
                    timeColumnWidth: timeColumnWidth,

                    /// Handed the pages so the headers can slide with them rather than flipping over
                    /// once the week has already changed.
                    pageControl: widget.pageControl,
                    semesterLength: widget.semesterLength,
                    maxWidth: constraints.maxWidth,
                  ),
                ),
              ),
            ),
          ],
        );

        if (!widget.enableVerticalScrolling) {
          /// Nothing scrolls in here, so the sheet takes its full height and the page around it does
          /// the scrolling. Confining it to the box it was given is what used to hide the last
          /// periods of the settings preview.
          return SizedBox(
            height: _dateRowHeight + timeIndicatorTopClearance + gridHeight,
            child: content,
          );
        }

        return content;
      },
    );
  }

  Widget _pages(double timeColumnWidth, double blockUnit, double maxWidth) {
    final PageController? control = widget.pageControl;
    if (control == null) {
      return ClassTableView(
        index: widget.singleIndex,
        timeColumnWidth: timeColumnWidth,
        blockUnit: blockUnit,
        maxWidth: maxWidth,
      );
    }
    return ClassTablePageView(
      controller: control,
      onPageChanged: widget.onPageChanged,
      itemCount: widget.semesterLength,
      itemBuilder: (context, index) => ClassTableView(
        index: index,
        timeColumnWidth: timeColumnWidth,
        blockUnit: blockUnit,
        maxWidth: maxWidth,
      ),
    );
  }
}

/// The current-time indicator layer: combines the time buoy on the timeline with the horizontal line
/// as a single connected whole, visible only on the current week.
///
/// Hidden while the week page moves or rests on another week. It appears only once the current
/// week page has settled.
class _CurrentTimeIndicatorLayer extends StatelessWidget {
  static const Duration _fadeDuration = Duration(milliseconds: 100);

  const _CurrentTimeIndicatorLayer({
    required this.pageControl,
    required this.singleIndex,
    required this.timeColumnWidth,
    required this.blockUnit,
    required this.maxWidth,
  });

  final PageController? pageControl;
  final int singleIndex;
  final double timeColumnWidth;
  final double blockUnit;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final ClasstableWidgetState controllers = ClasstableScope.of(context);
    final pages = pageControl;

    return ListenableBuilder(
      listenable: Listenable.merge([
        controllers.now,
        if (pages != null && pages.hasClients)
          pages.position.isScrollingNotifier,
      ]),
      builder: (context, _) {
        final int currentWeek = controllers.currentWeek;
        final double? page = pages != null && pages.hasClients
            ? pages.page
            : null;
        final bool visible = pages == null
            ? singleIndex == currentWeek
            : page != null &&
                  !pages.position.isScrollingNotifier.value &&
                  (page - currentWeek).abs() <= 0.001;

        final Positioned? indicator = _buildIndicator(
          context: context,
          controllers: controllers,
          currentWeek: currentWeek,
        );

        if (indicator == null) {
          return const SizedBox.shrink();
        }

        return _fadeIndicator(indicator, visible: visible);
      },
    );
  }

  Widget _fadeIndicator(Positioned indicator, {required bool visible}) {
    return AnimatedOpacity(
      opacity: visible ? 1 : 0,
      duration: _fadeDuration,
      child: IgnorePointer(
        child: Stack(clipBehavior: Clip.none, children: [indicator]),
      ),
    );
  }

  Positioned? _buildIndicator({
    required BuildContext context,
    required ClasstableWidgetState controllers,
    required int currentWeek,
  }) {
    final DateTime weekStart = controllers.startDay
        .add(Duration(days: 7 * controllers.offset))
        .add(Duration(days: 7 * currentWeek));

    return CurrentTimeIndicator.build(
      context: context,
      now: controllers.currentTime,
      weekStart: weekStart,
      leftRow: timeColumnWidth,
      blockWidth: (maxWidth - timeColumnWidth) / 7,

      /// The first period starts at the top of the grid, matching the class cards and time labels.
      blockHeight: (double count) => count * blockUnit,
    );
  }
}
