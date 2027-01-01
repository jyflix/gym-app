import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../icons.dart';
import '../motion/flex_text.dart';
import '../motion/reveal.dart';
import '../motion/springs.dart';
import '../motion/tab_ping.dart';
import '../paint/floor.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../theme/type.dart';
import 'buttons.dart';

/// An icon in the top bar. The screen colours it to suit what is behind it.
class BarAction {
  const BarAction(this.icon, this.label, this.onTap, {this.badge = 0});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final int badge;
}

/// Wrap a child of [KScreen] in this to let it run to the screen edges.
class Bleed extends StatelessWidget {
  const Bleed({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

/// The frame of every screen: a top bar, a large title that flexes in and folds
/// away on scroll, and content that arrives in order.
///
/// Give it a [hero] to open on the dark gym floor. Pass content as [children]
/// (spaced and staggered for you) or as [slivers] when a list is long.
class KScreen extends StatefulWidget {
  const KScreen({
    super.key,
    this.title,
    this.subtitle,
    this.hero,
    this.actions = const [],
    this.leading,
    this.children = const [],
    this.slivers = const [],
    this.gap = Gap.xl,
    this.bottom,
    this.controller,
    this.floorSeed = 3,
    this.showBack = true,
    this.resizeForKeyboard = true,
  });

  final String? title;
  final String? subtitle;

  /// Content on the rubber floor below the title. Inherits light text.
  final Widget? hero;
  final List<BarAction> actions;

  /// Replaces the back button. On tab roots there is none by default.
  final Widget? leading;
  final List<Widget> children;

  /// Used after [children]. Add your own side gutters with [pagePadding].
  final List<Widget> slivers;

  /// Space between [children].
  final double gap;

  /// Pinned to the bottom, above the content: the screen's main action.
  final Widget? bottom;
  final ScrollController? controller;
  final int floorSeed;
  final bool showBack;
  final bool resizeForKeyboard;

  /// Side gutters that also centre the content on tablets.
  static EdgeInsets pagePadding(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return EdgeInsets.symmetric(
      horizontal: math.max(Gap.page, (width - 620) / 2),
    );
  }

  @override
  State<KScreen> createState() => _KScreenState();
}

class _KScreenState extends State<KScreen> {
  final _offset = ValueNotifier<double>(0);
  ScrollController? _own;
  double _foldAt = 44;

  /// Height of everything above the page, and of the screen.
  double _heroHeight = 0;
  double _viewHeight = 0;
  double _bottomHeight = 0;

  ValueNotifier<int>? _ping;

  static const _barHeight = 58.0;

  /// Where the page fades out above a pinned button.
  static const _fade = 22.0;

  ScrollController get _scroll =>
      widget.controller ?? (_own ??= ScrollController());

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final ping = TabPing.maybeOf(context);
    if (ping == _ping) return;
    _ping?.removeListener(_toTop);
    _ping = ping?..addListener(_toTop);
  }

  void _toTop() {
    if (!_scroll.hasClients || !TickerMode.valuesOf(context).enabled) return;
    _scroll.animateTo(0, duration: Motion.slow, curve: Motion.move);
  }

  @override
  void dispose() {
    _ping?.removeListener(_toTop);
    _offset.dispose();
    _own?.dispose();
    super.dispose();
  }

  bool _onScroll(ScrollNotification n) {
    if (n.depth == 0 && n.metrics.axis == Axis.vertical) {
      _offset.value = n.metrics.pixels;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final media = MediaQuery.of(context);
    _viewHeight = media.size.height;
    final top = media.padding.top;
    final gutter = KScreen.pagePadding(context);
    final hero = widget.hero != null;
    final canPop = ModalRoute.of(context)?.canPop ?? false;
    final leading =
        widget.leading ??
        (canPop && widget.showBack ? const _BackButton() : null);

    final heading = widget.title == null
        ? null
        : Padding(
            padding: gutter,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: FlexText(
                    widget.title!,
                    style: KType.display.tint(hero ? k.onFloor : k.ink),
                  ),
                ),
                if (widget.subtitle != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: Text(
                      widget.subtitle!,
                      style: KType.body.tint(hero ? k.onFloorMuted : k.muted),
                    ),
                  ),
              ],
            ),
          );

    final bottomInset = widget.bottom == null
        ? media.padding.bottom + Gap.xl
        : _bottomHeight + Gap.lg;

    // Each part reaches one pixel up, so no seam shows between them.
    final page = BoxDecoration(
      color: k.bg,
      boxShadow: [BoxShadow(color: k.bg, offset: const Offset(0, -1))],
    );

    final content = CustomScrollView(
      controller: _scroll,
      physics: const AlwaysScrollableScrollPhysics(),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverToBoxAdapter(
          child: MeasureSize(
            onChange: (s) {
              _heroHeight = s.height;
              final fold = math.max(8.0, s.height - _barHeight - top - 26);
              if ((fold - _foldAt).abs() > 1) setState(() => _foldAt = fold);
            },
            child: hero
                ? _hero(context, heading, top)
                : Padding(
                    padding: EdgeInsets.only(
                      top: top + _barHeight + (leading == null ? 0 : 8),
                      bottom: heading == null ? 0 : 20,
                    ),
                    child: heading,
                  ),
          ),
        ),
        if (widget.children.isNotEmpty)
          DecoratedSliver(
            decoration: page,
            sliver: SliverList.separated(
              // With them, Flutter 3.50 throws for screen readers when a tall
              // child changes while a closing sheet still covers the page.
              addSemanticIndexes: false,
              itemCount: widget.children.length,
              separatorBuilder: (_, _) => SizedBox(height: widget.gap),
              itemBuilder: (context, i) {
                final child = widget.children[i];
                return Reveal(
                  index: i + 1,
                  child: child is Bleed
                      ? child
                      : Padding(padding: gutter, child: child),
                );
              },
            ),
          ),
        for (final s in widget.slivers)
          DecoratedSliver(decoration: page, sliver: s),
        SliverFillRemaining(
          hasScrollBody: false,
          child: ColoredBox(
            color: k.bg,
            child: SizedBox(height: bottomInset),
          ),
        ),
      ],
    );

    return RevealScope(
      child: Scaffold(
        backgroundColor: k.bg,
        resizeToAvoidBottomInset: widget.resizeForKeyboard,
        body: NotificationListener<ScrollNotification>(
          onNotification: _onScroll,
          child: Stack(
            children: [
              // Shows when the page is pulled past its top.
              if (hero)
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  height: media.size.height * .5,
                  child: ColoredBox(color: k.floor),
                ),
              Positioned.fill(child: content),
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                child: _TopBar(
                  offset: _offset,
                  foldAt: _foldAt,
                  height: _barHeight,
                  title: widget.title,
                  leading: leading,
                  actions: widget.actions,
                  onFloor: hero,
                  gutter: gutter,
                ),
              ),
              if (widget.bottom != null)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: MeasureSize(
                    onChange: (s) {
                      if (s.height != _bottomHeight) {
                        setState(() => _bottomHeight = s.height);
                      }
                    },
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [k.bg.withValues(alpha: 0), k.bg, k.bg],
                          // Solid where the button starts, so nothing peeks past
                          // its round corners.
                          stops: [0, _fade / math.max(_bottomHeight, 90), 1],
                        ),
                      ),
                      child: Padding(
                        padding:
                            gutter +
                            EdgeInsets.only(
                              top: _fade,
                              bottom: math.max(media.padding.bottom, 14) + 2,
                            ),
                        child: Reveal(
                          index: 5,
                          from: const Offset(0, 40),
                          child: widget.bottom!,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _hero(BuildContext context, Widget? heading, double top) {
    final k = context.k;
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: top + _barHeight + 8),
        AnimatedBuilder(
          animation: _offset,
          builder: (context, child) {
            // It lags behind the page, but only once its end is in view, so
            // the page never slides over a button you still have to reach.
            final below = math.max(0.0, _heroHeight - _viewHeight);
            final o = math.max(0.0, _offset.value - below);
            return Transform.translate(
              offset: Offset(0, o * .28),
              child: Opacity(
                opacity: (1 - o / math.max(1, _foldAt - below) * .9).clamp(
                  0,
                  1,
                ),
                child: child,
              ),
            );
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [?heading, widget.hero!],
          ),
        ),
        const V(20),
        // The chalk-coloured page starts here, with rounded shoulders.
        Container(
          height: 26,
          decoration: BoxDecoration(
            color: k.bg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          ),
        ),
      ],
    );
    return DefaultTextStyle.merge(
      style: TextStyle(color: k.onFloor),
      child: IconTheme.merge(
        data: IconThemeData(color: k.onFloor),
        child: ClipRect(
          child: Stack(
            children: [
              // Ends a pixel early, so it never shows under the page when the
              // height falls between two physical pixels.
              Positioned.fill(
                bottom: 1,
                child: RubberFloor(seed: widget.floorSeed),
              ),
              content,
            ],
          ),
        ),
      ),
    );
  }
}

class _BackButton extends StatelessWidget {
  const _BackButton();

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.offset,
    required this.foldAt,
    required this.height,
    required this.title,
    required this.leading,
    required this.actions,
    required this.onFloor,
    required this.gutter,
  });

  final ValueNotifier<double> offset;
  final double foldAt;
  final double height;
  final String? title;
  final Widget? leading;
  final List<BarAction> actions;
  final bool onFloor;
  final EdgeInsets gutter;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final top = MediaQuery.paddingOf(context).top;
    return AnimatedBuilder(
      animation: offset,
      builder: (context, _) {
        final t = ((offset.value - foldAt) / 26).clamp(0.0, 1.0);
        final dark = onFloor && t < .5;
        final ink = onFloor ? Color.lerp(k.onFloor, k.ink, t)! : k.ink;
        final well = onFloor
            ? Color.lerp(k.floorRaised, k.sunken, t)!
            : k.sunken;
        final lead = leading is _BackButton
            ? KIconButton(
                Ph.arrowLeft,
                label: 'Back',
                color: ink,
                background: well,
                onPressed: () => Navigator.maybePop(context),
              )
            : leading;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: dark || k.isDark
              ? SystemUiOverlayStyle.light
              : SystemUiOverlayStyle.dark,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: k.bg.withValues(alpha: t),
              border: Border(
                bottom: BorderSide(color: k.line.withValues(alpha: t)),
              ),
            ),
            child: Padding(
              padding: EdgeInsets.only(top: top) + gutter,
              child: SizedBox(
                height: height,
                child: Row(
                  children: [
                    if (lead != null) ...[lead, const H(Gap.md)],
                    Expanded(
                      child: title == null
                          ? const SizedBox.shrink()
                          : ExcludeSemantics(
                              child: Opacity(
                                opacity: t,
                                child: Transform.translate(
                                  offset: Offset(0, 10 * (1 - t)),
                                  child: Text(
                                    title!,
                                    style: KType.heading
                                        .wide(62 + 48 * t)
                                        .tint(ink),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                            ),
                    ),
                    for (final a in actions) ...[
                      const H(Gap.sm),
                      KIconButton(
                        a.icon,
                        label: a.label,
                        badge: a.badge,
                        color: ink,
                        background: well,
                        onPressed: a.onTap,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Reports its child's size after layout.
class MeasureSize extends SingleChildRenderObjectWidget {
  const MeasureSize({super.key, required this.onChange, super.child});

  final ValueChanged<Size> onChange;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderMeasureSize(onChange);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderMeasureSize renderObject,
  ) {
    renderObject.onChange = onChange;
  }
}

class RenderMeasureSize extends RenderProxyBox {
  RenderMeasureSize(this.onChange);

  ValueChanged<Size> onChange;
  Size? _last;

  @override
  void performLayout() {
    super.performLayout();
    if (size == _last) return;
    _last = size;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (attached) onChange(size);
    });
  }
}
