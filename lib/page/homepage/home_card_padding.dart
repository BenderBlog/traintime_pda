// Copyright 2023-2025 BenderBlog Rodriguez and contributors
// Copyright 2025 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0

import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:material_ui/material_ui.dart';
import 'package:styled_widget/styled_widget.dart';
import 'package:watermeter/page/public_widget/container_transform.dart';

enum HomeCardType { plain, filled, warning }

const _cardRadius = BorderRadius.all(Radius.circular(14));

extension HomeCardPadding on Widget {
  Widget withHomeCardStyle(
    BuildContext context, {
    HomeCardType type = HomeCardType.plain,
    FutureOr<void> Function()? onPressed,
    FutureOr<bool> Function()? beforeNavigate,
    bool enableContainerTransform = false,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return _HomeCardButton(
      onPressed: onPressed,
      beforeNavigate: beforeNavigate,
      enableContainerTransform: enableContainerTransform,
      style: ButtonStyle(
        padding: const WidgetStatePropertyAll(EdgeInsets.zero),
        shape: const WidgetStatePropertyAll(
          RoundedSuperellipseBorder(borderRadius: _cardRadius),
        ),
        iconColor: WidgetStatePropertyAll(colorScheme.primary),
        iconSize: WidgetStateProperty.all(20),
        backgroundColor: WidgetStatePropertyAll(switch (type) {
          HomeCardType.warning => colorScheme.errorContainer,
          HomeCardType.filled => colorScheme.surfaceContainerHigh,
          HomeCardType.plain => colorScheme.surfaceContainerLow,
        }),
        foregroundColor: WidgetStatePropertyAll(
          type == HomeCardType.warning
              ? colorScheme.onErrorContainer
              : colorScheme.onSurfaceVariant,
        ),
        side: WidgetStateProperty.resolveWith((states) {
          if (type == HomeCardType.warning) {
            return BorderSide(color: colorScheme.error);
          }
          if (type == HomeCardType.filled) {
            return BorderSide.none;
          }
          if (states.contains(WidgetState.hovered) ||
              states.contains(WidgetState.focused) ||
              states.contains(WidgetState.pressed)) {
            return BorderSide(
              color: colorScheme.primary.withValues(alpha: 0.6),
            );
          }
          return BorderSide(color: colorScheme.surfaceContainerHighest);
        }),
      ),
      child: DefaultTextStyle(
        style: TextStyle(
          color: type == HomeCardType.warning
              ? colorScheme.onErrorContainer
              : Theme.of(context).brightness == Brightness.dark
              ? colorScheme.onSurface
              : colorScheme.onSurfaceVariant,
        ),
        child: this,
      ),
    ).padding(all: 4);
  }
}

class _HomeCardButton extends StatefulWidget {
  const _HomeCardButton({
    required this.onPressed,
    required this.beforeNavigate,
    required this.enableContainerTransform,
    required this.style,
    required this.child,
  });

  final FutureOr<void> Function()? onPressed;
  final FutureOr<bool> Function()? beforeNavigate;
  final bool enableContainerTransform;
  final ButtonStyle style;
  final Widget child;

  @override
  State<_HomeCardButton> createState() => _HomeCardButtonState();
}

class _HomeCardButtonState extends State<_HomeCardButton> {
  bool _handlingPress = false;

  Future<ContainerTransformSource?> _capture() async {
    final boundary = context.findRenderObject();
    if (boundary is! RenderRepaintBoundary || !boundary.hasSize) return null;

    ui.Image? snapshot;
    try {
      // A press can invalidate the button's ink painting.
      if (boundary.debugNeedsPaint) {
        await WidgetsBinding.instance.endOfFrame;
      }
      if (!mounted || !boundary.attached) return null;
      final ratio = MediaQuery.devicePixelRatioOf(
        context,
      ).clamp(1.0, 2.0).toDouble();
      snapshot = await boundary.toImage(pixelRatio: ratio);
    } catch (_) {
      // The container can still morph using the card bounds without a snapshot.
    }

    if (!mounted ||
        !boundary.attached ||
        !widget.enableContainerTransform ||
        !canStartContainerTransform(context)) {
      snapshot?.dispose();
      return null;
    }
    final rect = Rect.fromPoints(
      boundary.localToGlobal(Offset.zero),
      boundary.localToGlobal(boundary.size.bottomRight(Offset.zero)),
    ).intersect(Offset.zero & MediaQuery.sizeOf(context));
    if (rect.isEmpty) {
      snapshot?.dispose();
      return null;
    }
    return ContainerTransformSource(
      fromRect: rect,
      fromRadius: _cardRadius,
      snapshot: snapshot,
    );
  }

  Future<void> _press() async {
    if (_handlingPress) return;
    _handlingPress = true;

    ContainerTransformSource? source;
    try {
      final beforeNavigate = widget.beforeNavigate;
      if (beforeNavigate != null && !(await beforeNavigate())) return;
      if (!mounted ||
          (beforeNavigate != null &&
              ModalRoute.of(context)?.isCurrent == false)) {
        return;
      }

      if (widget.enableContainerTransform &&
          canStartContainerTransform(context)) {
        source = await _capture();
        if (!mounted || ModalRoute.of(context)?.isCurrent == false) return;
      }

      ContainerTransformSource.pending = source;
      // A route is built synchronously, while its Future may last until pop.
      widget.onPressed?.call();
    } finally {
      ContainerTransformSource.pending = null;
      source?.dispose();
      _handlingPress = false;
    }
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: OutlinedButton(
      clipBehavior: Clip.antiAlias,
      style: widget.style,
      onPressed: widget.onPressed == null ? null : _press,
      child: widget.child,
    ),
  );
}
