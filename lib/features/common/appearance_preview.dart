import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/role_style.dart';
import '../../core/core.dart';
import '../../core/widgets/avatar.dart';
import '../../data/data.dart';
import 'presence.dart';

/// How the app will look, as a picture you can work: a plate rolls across it
/// and leaves the dark behind. Halfway means that the phone decides.
///
/// Drag the plate or pick a word, it is the same thing.
class AppearancePicker extends ConsumerStatefulWidget {
  const AppearancePicker({super.key});

  @override
  ConsumerState<AppearancePicker> createState() => _AppearancePickerState();
}

class _AppearancePickerState extends ConsumerState<AppearancePicker>
    with SingleTickerProviderStateMixin {
  /// From light to dark, with both in the middle.
  static const _stops = [Appearance.light, Appearance.system, Appearance.dark];
  static const _height = 196.0;
  static const _plate = 54.0;
  static const _edge = 14.0;

  /// 0 is light, 1 is dark.
  late final AnimationController _at = AnimationController.unbounded(
    vsync: this,
    value: _placeOf(ref.read(prefsProvider).appearance),
  );
  final Map<Brightness, ThemeData> _themes = {};
  Plate? _themed;

  static double _placeOf(Appearance a) => _stops.indexOf(a) / 2;

  static String _word(Appearance a) => switch (a) {
    Appearance.light => 'Light',
    Appearance.system => 'Auto',
    Appearance.dark => 'Dark',
  };

  static IconData _icon(double at) => switch (at) {
    < .25 => Ph.sunFill,
    < .75 => Ph.circleHalfFill,
    _ => Ph.moonFill,
  };

  void _pick(Appearance a) {
    Motion.reduced(context)
        ? _at.value = _placeOf(a)
        : _at.springTo(_placeOf(a), mass: Mass.kg25);
    if (ref.read(prefsProvider).appearance == a) return;
    ref.read(prefsProvider.notifier).change((p) => p.copyWith(appearance: a));
  }

  void _drag(DragUpdateDetails d, double way) =>
      _at.value = (_at.value + d.delta.dx / way).clamp(-.02, 1.02);

  void _release(DragEndDetails d, double way) {
    final aim = _at.value + d.velocity.pixelsPerSecond.dx / way * .18;
    Haptics.fire(Haptic.medium);
    _pick(_stops[(aim * 2).round().clamp(0, 2)]);
  }

  ThemeData _theme(Plate plate, Brightness b) {
    if (_themed != plate) _themes.clear();
    _themed = plate;
    return _themes[b] ??= buildKTheme(
      plate,
      b,
      colourless: context.k.colourless,
    );
  }

  @override
  void dispose() {
    _at.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final choice = ref.watch(prefsProvider.select((p) => p.appearance));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: Container(
            height: _height,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(Corner.card),
            ),
            foregroundDecoration: BoxDecoration(
              borderRadius: BorderRadius.circular(Corner.card),
              border: Border.all(color: k.line),
            ),
            child: LayoutBuilder(
              builder: (context, box) {
                final way = box.maxWidth - _plate - _edge * 2;
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onHorizontalDragStart: (_) => _at.stop(),
                  onHorizontalDragUpdate: (d) => _drag(d, way),
                  onHorizontalDragEnd: (d) => _release(d, way),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      for (final b in Brightness.values.reversed)
                        ClipRect(
                          clipper: _Part(_at, behind: b == Brightness.dark),
                          child: _Scene(theme: _theme(k.plate, b)),
                        ),
                      Positioned(
                        left: _edge,
                        bottom: _rail,
                        child: AnimatedBuilder(
                          animation: _at,
                          builder: (context, _) => Transform.translate(
                            offset: Offset(_at.value * way, 0),
                            child: PlateDisc(
                              plate: k.plateOnPage,
                              size: _plate,
                              detail: PlateDetail.simple,
                              turn: _at.value * way / (math.pi * _plate),
                              child: Icon(
                                _icon(_at.value),
                                size: 23,
                                color: k.plateOnPage.onFill,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
        const V(Gap.md),
        KSegmented(
          options: _stops,
          value: choice,
          labelOf: _word,
          onChanged: _pick,
        ),
        const V(Gap.sm),
        Text(
          'Auto follows your phone.',
          textAlign: TextAlign.center,
          style: KType.caption.tint(k.muted),
        ),
      ],
    );
  }
}

/// Height of the rail the plate rolls on.
const _rail = 12.0;

/// The part of the picture [behind] the plate, or the part still ahead of it.
class _Part extends CustomClipper<Rect> {
  const _Part(this.at, {required this.behind}) : super(reclip: at);

  final Animation<double> at;
  final bool behind;

  @override
  Rect getClip(Size size) {
    final x = size.width * at.value.clamp(0, 1);
    return behind
        ? Rect.fromLTRB(0, 0, x, size.height)
        // A pixel of overlap, so no gap can open between the two.
        : Rect.fromLTRB(
            x < size.width ? math.max(0, x - 1) : x,
            0,
            size.width,
            size.height,
          );
  }

  @override
  bool shouldReclip(_Part old) => old.at != at || old.behind != behind;
}

/// A bit of the app in one of its two lights.
class _Scene extends ConsumerWidget {
  const _Scene({required this.theme});

  final ThemeData theme;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider);
    final line = ref.watch(gymProvider.select((g) => g.info.tagline));
    final title = me == null
        ? ''
        : ref.watch(gymProvider.select((g) => titleOf(g, me)));
    return RepaintBoundary(
      child: Theme(
        data: theme,
        child: Builder(
          builder: (context) {
            final k = context.k;
            return MediaQuery.withNoTextScaling(
              child: ColoredBox(
                color: k.bg,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 18, 18, 0),
                      child: Text(
                        line,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: KType.display.size(28).tint(k.ink),
                      ),
                    ),
                    const V(12),
                    if (me != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: KCard(
                          padding: const EdgeInsets.fromLTRB(10, 9, 14, 9),
                          radius: Corner.control,
                          child: Row(
                            children: [
                              PersonAvatar(look: me.look, size: 36),
                              const H(Gap.md),
                              Expanded(
                                flex: 3,
                                child: Text(
                                  me.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: KType.strong.tint(k.ink),
                                ),
                              ),
                              const H(Gap.sm),
                              Expanded(
                                flex: 2,
                                child: Text(
                                  me.role == Role.guest ? me.role.kg : title,
                                  textAlign: TextAlign.end,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: KType.label.tint(k.accentInk),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    const Spacer(),
                    SizedBox(
                      height: _rail,
                      child: ColoredBox(color: k.line),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
