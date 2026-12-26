// Copyright 2026 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;

import 'package:material_ui/material_ui.dart';

const containerTransformForwardDuration = Duration(milliseconds: 420);
const containerTransformReverseDuration = Duration(milliseconds: 320);

/// 没有来源卡片时用的短过渡：不然页面会是"闪现"出来的。
const containerTransformPlainDuration = Duration(milliseconds: 220);

/// Shares the full split-view constraints with both panes and their routes.
class ContainerTransformLayout extends StatelessWidget {
  const ContainerTransformLayout({
    super.key,
    required this.breakpoint,
    required this.child,
  });

  final double breakpoint;
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => _ContainerTransformLayout(
      isSinglePane: constraints.maxWidth <= breakpoint,
      child: child,
    ),
  );
}

class _ContainerTransformLayout extends InheritedWidget {
  const _ContainerTransformLayout({
    required this.isSinglePane,
    required super.child,
  });

  final bool isSinglePane;

  @override
  bool updateShouldNotify(_ContainerTransformLayout oldWidget) =>
      isSinglePane != oldWidget.isSinglePane;
}

bool canStartContainerTransform(BuildContext context) =>
    defaultTargetPlatform != TargetPlatform.iOS &&
    !MediaQuery.disableAnimationsOf(context) &&
    (context
            .dependOnInheritedWidgetOfExactType<_ContainerTransformLayout>()
            ?.isSinglePane ??
        true);

/// Allows destination widgets to skip their own entrance on a morph route.
bool hasContainerTransformArrival(BuildContext context) =>
    context.dependOnInheritedWidgetOfExactType<_ContainerTransformArrival>() !=
    null;

class _ContainerTransformArrival extends InheritedWidget {
  const _ContainerTransformArrival({required super.child});

  @override
  bool updateShouldNotify(_ContainerTransformArrival oldWidget) => false;
}

/// One-shot handoff from a home card to Routes.resolveRoute.
/// Clear after the navigation callback too, in case navigation was skipped.
class ContainerTransformSource {
  ContainerTransformSource({
    required this.fromRect,
    required this.fromRadius,
    ui.Image? snapshot,
  }) : _snapshot = snapshot;

  final Rect fromRect;
  final BorderRadius fromRadius;
  ui.Image? _snapshot;
  static ContainerTransformSource? pending;
  static ContainerTransformSource? _consumed;

  static ContainerTransformSource? consume() {
    final source = pending;
    pending = null;
    _consumed?.dispose();
    _consumed = source;
    return source;
  }

  // Routes forwards only the rect and radius. Transfer image ownership here
  // while that synchronous route resolution is still in progress.
  static ui.Image? _takeSnapshot(Rect? fromRect) {
    final source = _consumed;
    _consumed = null;
    if (source == null) return null;
    if (!identical(source.fromRect, fromRect)) {
      source.dispose();
      return null;
    }
    final snapshot = source._snapshot;
    source._snapshot = null;
    return snapshot;
  }

  /// Release an image if navigation did not hand it to a transform route.
  void dispose() {
    if (identical(_consumed, this)) _consumed = null;
    _snapshot?.dispose();
    _snapshot = null;
  }
}

/// 打开页面时下面那层（首页）缩一点、带点圆角，也就是 iOS / HyperOS 那种"下沉"。
///
/// 首页在另一个 Navigator 里，路由碰不到它，所以用一个全局值让它自己动：
/// 路由的转场驱动这个值，首页用 [ContainerTransformSink] 监听。
final ValueNotifier<double> containerTransformSink = ValueNotifier<double>(0);

/// 包住首页的那个 Sink 自己的 key：BasedSplitView 要求 leftWidget 必须带 key。
final GlobalKey containerTransformSinkKey = GlobalKey();

/// 包在首页外面，跟着 [containerTransformSink] 缩放。
class ContainerTransformSink extends StatelessWidget {
  const ContainerTransformSink({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<double>(
      valueListenable: containerTransformSink,
      child: child,
      builder: (context, value, child) {
        if (value <= 0.001) return child!;
        return ColoredBox(
          // 缩下去之后后面不能是黑的：先铺一层 App 自己的底色。
          color: Theme.of(context).scaffoldBackgroundColor,
          child: Transform.scale(
            scale: 1 - 0.05 * value,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16 * value),
              child: child,
            ),
          ),
        );
      },
    );
  }
}

/// 把路由动画值同步给 [containerTransformSink]，页面离开时归零。
class _SinkDriver extends StatefulWidget {
  const _SinkDriver({required this.animation});

  final Animation<double> animation;

  @override
  State<_SinkDriver> createState() => _SinkDriverState();
}

class _SinkDriverState extends State<_SinkDriver> {
  static final _drivers = <_SinkDriverState>[];

  void _sync() {
    if (identical(_drivers.lastOrNull, this)) {
      containerTransformSink.value = widget.animation.value;
    }
  }

  @override
  void initState() {
    super.initState();
    widget.animation.addListener(_sync);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _drivers.add(this);
      _sync();
    });
  }

  @override
  void dispose() {
    widget.animation.removeListener(_sync);
    _drivers.remove(this);
    // The home listener cannot rebuild while Flutter is finalizing this route.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      containerTransformSink.value =
          _drivers.lastOrNull?.widget.animation.value ?? 0;
    });
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

/// 直线插值，不要走弧线。
///
/// 之前这里做过"中心弧线"，结果长条形的卡片打开时会明显左右抽动
/// （卡片越长横向偏移越大）。参考里说的非线性是**时间曲线**，不是空间路径。
class ContainerTransformRectTween extends RectTween {
  ContainerTransformRectTween({super.begin, super.end});
}

/// 动画期间用「目标的快照」代替真实页面绘制。
///
/// 真实页面始终留在树里（照常构建、布局、保持存活），只是当快照可用时
/// 用 `Opacity(0)` 让它**不参与绘制**（Flutter 在 alpha 为 0 时会直接跳过绘制），
/// 画面上由那张位图顶上。落地时把快照撤掉，露出来的就是已经建好的真实页面 ——
/// 不重建、不闪、也不需要课表做任何配合。
class _ContainerTransformSurface extends StatefulWidget {
  const _ContainerTransformSurface({
    required this.child,
    required this.showSnapshot,
  });

  final Widget child;
  final bool showSnapshot;

  @override
  State<_ContainerTransformSurface> createState() =>
      _ContainerTransformSurfaceState();
}

class _ContainerTransformSurfaceState
    extends State<_ContainerTransformSurface> {
  final GlobalKey _boundaryKey = GlobalKey();
  ui.Image? _snapshot;

  /// 快照前要多等的帧数。
  ///
  /// 为什么不是首帧：有些页面要**首帧之后**才量出自己的布局再 setState
  /// （课表页就是，量完日期栏高度再把网格下移几十像素）。首帧抓到的快照
  /// 会停在"量之前"的位置，转场落地露出真实页面时就跳一下 —— 也就是用户
  /// 看到的"弹一下"。
  ///
  /// 只多等**一帧**：等够布局落地就行。等太多帧的代价是这几帧里只能画真页面
  /// （课表这种带壁纸模糊的页面每帧都很贵），开页会卡。
  static const _captureDelayFrames = 1;

  @override
  void initState() {
    super.initState();
    _captureAfter(_captureDelayFrames);
  }

  void _captureAfter(int framesLeft) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (framesLeft > 0) {
        _captureAfter(framesLeft - 1);
        return;
      }
      _capture();
    });
  }

  Future<void> _capture() async {
    if (!mounted || !widget.showSnapshot) return;
    final boundary = _boundaryKey.currentContext?.findRenderObject();
    if (boundary is! RenderRepaintBoundary) return;
    try {
      // 回到 2x：3x 的整屏位图 ~13MB，抓图本身就会顶掉一帧（课表这种大页面
      // 开页直接卡一下）。2x 文字略软，但只有 420ms，比卡顿可接受。
      final ratio = MediaQuery.devicePixelRatioOf(
        context,
      ).clamp(1.0, 2.0).toDouble();
      final image = await boundary.toImage(pixelRatio: ratio);
      if (!mounted || !widget.showSnapshot) {
        image.dispose();
        return;
      }
      setState(() {
        _snapshot?.dispose();
        _snapshot = image;
      });
    } catch (_) {
      // 抓不到就继续画真实页面，最多是回到原来的表现。
    }
  }

  @override
  void dispose() {
    _snapshot?.dispose();
    super.dispose();
  }

  /// 落地时的交叉淡化时长。
  ///
  /// 快照终究是"过去某一帧"的画面，和落地时的真实页面可能有细微差别
  /// （异步内容、首帧后才量的尺寸）。所以收尾不能是"真页面瞬间全亮 + 快照慢慢淡出"
  /// —— 那样两层会同时画出来，看着是双重影。改成两边同时淡：真页面淡入、
  /// 快照淡出，观感就是一次柔和的过渡。
  static const _handoverFade = Duration(milliseconds: 160);

  @override
  Widget build(BuildContext context) {
    final snapshot = _snapshot;
    final useSnapshot = widget.showSnapshot && snapshot != null;
    return Stack(
      fit: StackFit.expand,
      children: [
        // 真页面在落地那一刻**直接全亮**，不做淡入：
        // 它一旦半透明，后面的首页就会透出来，观感是"闪一下背景"。
        // 内容上的细微差别交给上面那层快照淡出来平滑。
        Opacity(
          opacity: useSnapshot ? 0 : 1,
          child: RepaintBoundary(key: _boundaryKey, child: widget.child),
        ),
        // 这一层必须**常驻**（只要还有快照），不能包在 `if (useSnapshot)` 里：
        // 一旦 showSnapshot 变 false，widget 会被直接从树里删掉，
        // AnimatedOpacity 根本没有机会淡出，落地就成了硬切。
        if (snapshot != null)
          IgnorePointer(
            child: AnimatedOpacity(
              opacity: useSnapshot ? 1 : 0,
              duration: _handoverFade,
              curve: Curves.easeOut,
              // 淡出结束后立即释放位图：一张 412×915@3x 的整屏快照约 13 MB，
              // 没必要在页面整个生命周期里一直留着。
              onEnd: () {
                if (!mounted || widget.showSnapshot) return;
                _snapshot?.dispose();
                setState(() => _snapshot = null);
              },
              child: RawImage(image: snapshot, fit: BoxFit.contain),
            ),
          ),
      ],
    );
  }
}

/// 「正在长大的窗口」：从控件的位置长到整屏，带圆角。
///
/// 页面本身尺寸恒定，只有这个窗口在动 —— 每帧只是换一个裁切形状，
/// 不会引起子树重新布局。
class _TransformWindowClipper extends CustomClipper<Path> {
  const _TransformWindowClipper({required this.rect, required this.radius});

  final Rect rect;
  final BorderRadius radius;

  @override
  Path getClip(Size size) =>
      Path()..addRRect(RRect.fromRectAndRadius(rect, radius.topLeft));

  @override
  bool shouldReclip(_TransformWindowClipper oldClipper) =>
      oldClipper.rect != rect || oldClipper.radius != radius;
}

/// The route owns the card image after the synchronous source handoff.
class _ContainerTransformRoute<T> extends PageRouteBuilder<T> {
  _ContainerTransformRoute({
    required this.cardSnapshot,
    required super.pageBuilder,
    required super.transitionsBuilder,
    required super.transitionDuration,
    required super.reverseTransitionDuration,
    super.settings,
  });

  final ui.Image? cardSnapshot;

  /// 不让上一页（首页）跟着跑自己的次级动画。
  ///
  /// 首页在单栏下是 Cupertino 路由，默认会随新路由做 1/3 屏的左移视差；
  /// 那个位移和「从卡片位置长大」的几何对不上，模糊背景会横向漂移。
  /// 首页的下沉由 [_SinkDriver] 单独负责，所以这里直接关掉。
  @override
  bool canTransitionFrom(TransitionRoute<dynamic> previousRoute) => false;

  @override
  void dispose() {
    super.dispose();
    cardSnapshot?.dispose();
  }
}

/// 有来源卡片就返回容器变形路由，否则退回普通路由。
///
/// 返回的是 [PageRoute]：iOS 上为了让系统的边缘返回手势继续可用，
/// 这里会退化成 [MaterialPageRoute]（详见函数内的说明）。
PageRoute<T> containerTransformRoute<T>({
  required WidgetBuilder builder,
  Rect? fromRect,
  BorderRadius? fromRadius,
  RouteSettings? settings,
}) {
  final hasSource = fromRect != null && !fromRect.isEmpty;
  final cardSnapshot = ContainerTransformSource._takeSnapshot(fromRect);
  // iOS 上保留系统的边缘滑动返回。
  //
  // Cupertino 的返回手势检测是在 `CupertinoRouteTransitionMixin.buildPageTransitions`
  // 里挂上去的，自定义 `transitionsBuilder` 拿不到它 —— 换成这个路由以后，
  // 从卡片打开的每个页面在 iOS 上都滑不回去了（Android 有系统返回键，所以没暴露）。
  // 与其用一个"好看但退不出"的转场，不如在 iOS 上老实走系统路由。
  if (defaultTargetPlatform == TargetPlatform.iOS) {
    cardSnapshot?.dispose();
    return MaterialPageRoute<T>(settings: settings, builder: builder);
  }
  var useMorph = hasSource;
  return _ContainerTransformRoute<T>(
    cardSnapshot: cardSnapshot,
    settings: settings,
    // Keeping the source route visible also prevents its Cupertino transition
    // from reacting to this route's secondary animation. No barrier dims it.
    // 有来源卡片：从卡片位置长到整屏。
    // 没有来源（比如从设置页打开「关于软件」）：不套这个动效，但也要有过渡。
    transitionDuration: hasSource
        ? containerTransformForwardDuration
        : containerTransformPlainDuration,
    reverseTransitionDuration: hasSource
        ? containerTransformReverseDuration
        : containerTransformPlainDuration,
    pageBuilder: (context, _, _) => builder(context),
    transitionsBuilder: (context, animation, _, child) {
      // 这个动效只属于「从首页卡片打开一个页面」。
      // 之前不管从哪进来都硬跑一次，还把首页的缩略图当背景画出来 ——
      // 从设置页打开「关于软件」时就露出了主页，明显不对。
      // Once the available layout changes, the opening card bounds are stale.
      // Keep the fallback on this route even if the layout returns to one pane.
      useMorph = useMorph && canStartContainerTransform(context);
      if (!useMorph) {
        return FadeTransition(
          opacity: animation.drive(CurveTween(curve: Curves.easeOut)),
          child: child,
        );
      }
      return LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.biggest;
          final corners = MediaQuery.displayCornerRadiiOf(context);
          final screenRadius = [
            corners?.topLeft.x ?? 0.0,
            corners?.topLeft.y ?? 0.0,
            corners?.topRight.x ?? 0.0,
            corners?.topRight.y ?? 0.0,
            corners?.bottomLeft.x ?? 0.0,
            corners?.bottomLeft.y ?? 0.0,
            corners?.bottomRight.x ?? 0.0,
            corners?.bottomRight.y ?? 0.0,
          ].reduce(math.max).toDouble();
          final rectTween = ContainerTransformRectTween(
            begin: fromRect,
            end: Offset.zero & size,
          );
          final startRadius = fromRadius ?? BorderRadius.circular(14);
          final endRadius = BorderRadius.circular(screenRadius);
          return AnimatedBuilder(
            animation: animation,
            // 页面按整屏尺寸构建（第一帧就是），下面只裁不缩。
            child: _ContainerTransformArrival(
              child: SizedBox(
                width: size.width,
                height: size.height,
                child: child,
              ),
            ),
            builder: (context, page) {
              final raw = animation.value;
              // 动画结束（落地）后不要再挂着背景模糊/遮罩/卡片层：
              // 路由落地后由 Flutter 隐藏下面的首页，返回时会重新显示。
              final settled = animation.status == AnimationStatus.completed;
              final isForward = animation.status == AnimationStatus.forward;
              // 不要在收尾处直接交回 child：那样会把 _SinkDriver 一起卸掉
              // （下沉值归零会打断首页）。快照只在前进阶段用：
              // 返回时用实时页面，否则会退回"进入那一刻"的旧画面。
              final t = Curves.fastOutSlowIn.transform(raw);
              final window = rectTween.lerp(t)!;
              // 等比铺满窗口所需的最小缩放（相当于 BoxFit.cover）。
              final coverScale = math.max(
                window.width / size.width,
                window.height / size.height,
              );
              final pageOffset = Offset(
                window.center.dx - size.width * coverScale / 2,
                window.center.dy - size.height * coverScale / 2,
              );
              // Position the image in page coordinates so the shared transform
              // maps it exactly onto the growing window, without cover cropping.
              final cardRect = Rect.fromLTWH(
                (window.left - pageOffset.dx) / coverScale,
                (window.top - pageOffset.dy) / coverScale,
                window.width / coverScale,
                window.height / coverScale,
              );
              final cardAlpha = (1 - t / 0.4).clamp(0.0, 1.0).toDouble();
              return Stack(
                children: [
                  // 驱动首页那层的"下沉"（首页在另一个 Navigator，只能靠全局值联动）。
                  _SinkDriver(animation: animation),
                  // 背景：**直接模糊活的背景**（BackdropFilter）。
                  // 之前试过「抓首页截图 + 在小图上模糊 + 放大」那套（小米专利的省算力做法），
                  // 但截图不会跟着首页一起下沉，于是截图和真实首页错开，看着是叠影。
                  // 模糊活内容就没这个问题。模糊半径同样从 0 长大，
                  // 所以第一帧和首页完全一致，不会跳变。
                  Positioned.fill(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (!settled && t > 0.001)
                          BackdropFilter(
                            filter: ui.ImageFilter.blur(
                              sigmaX: 10 * t,
                              sigmaY: 10 * t,
                            ),
                            child: const ColoredBox(color: Color(0x00000000)),
                          ),
                        if (!settled)
                          ColoredBox(
                            color: Colors.black.withValues(alpha: 0.32 * t),
                          ),
                      ],
                    ),
                  ),
                  // 页面**等比铺满**正在长大的窗口（相当于 BoxFit.cover），
                  // 但动画期间画的是它的**快照**，不是它本人。
                  //
                  // 为什么：课表这类重页面内部有 ImageFiltered(壁纸模糊)、MaskFilter.blur(面板阴影)
                  // 和大量裁切，被外层「每帧变化的缩放 + 裁切」一折腾，栅格化缓存就用不上了，
                  // 于是每帧都在重做滤镜 —— 实测很卡。快照方案把动画期间要画的东西
                  // 压缩成**一张位图**：缩放与裁切都只作用在这张图上，必顺。
                  // （页面本身仍然照常构建、布局、保持存活，只是动画期间不参与绘制；
                  //   落地时把快照撤掉，露出来的就是已经建好的真实页面，无缝、不重建。）
                  Positioned.fill(
                    child: ClipPath(
                      clipper: _TransformWindowClipper(
                        rect: window,
                        radius: BorderRadius.lerp(startRadius, endRadius, t)!,
                      ),
                      child: Transform(
                        alignment: Alignment.topLeft,
                        transform: Matrix4.identity()
                          ..translateByDouble(
                            pageOffset.dx,
                            pageOffset.dy,
                            0,
                            1,
                          )
                          ..scaleByDouble(coverScale, coverScale, 1, 1),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            IgnorePointer(
                              ignoring: !settled,
                              child: _ContainerTransformSurface(
                                showSnapshot: isForward && raw < 0.999,
                                child: ColoredBox(
                                  color: Theme.of(
                                    context,
                                  ).scaffoldBackgroundColor,
                                  child: page,
                                ),
                              ),
                            ),
                            if (!settled &&
                                cardSnapshot != null &&
                                cardAlpha > 0)
                              Positioned.fromRect(
                                rect: cardRect,
                                child: IgnorePointer(
                                  child: RawImage(
                                    image: cardSnapshot,
                                    fit: BoxFit.contain,
                                    color: Colors.white.withValues(
                                      alpha: cardAlpha,
                                    ),
                                    colorBlendMode: BlendMode.modulate,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      );
    },
  );
}
