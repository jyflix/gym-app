import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../motion/cross_fade.dart';
import '../../domain/look.dart';
import '../haptics.dart';
import '../icons.dart';
import '../motion/pressable.dart';
import '../motion/rolling_number.dart';
import '../motion/spring_builder.dart';
import '../motion/springs.dart';
import '../theme/palette.dart';
import '../theme/plates.dart';
import '../theme/tokens.dart';
import '../theme/type.dart';
import 'buttons.dart';
import 'mono.dart';
import 'screen.dart';

/// A drawn portrait of one person, so lists feel like people without photos.
///
/// [size] is everything it takes up, [ring] included, so rows line up whether
/// or not someone has one. Cheap enough for long lists: every face is drawn
/// once and then stamped.
class PersonAvatar extends StatelessWidget {
  const PersonAvatar({
    super.key,
    required this.look,
    this.size = 44,
    this.ring,
    this.present = false,
    this.label,
  });

  final AvatarLook look;
  final double size;

  /// Draws a coloured outline with a gap, for example around the person who is
  /// signed in.
  final Color? ring;

  /// Adds a green dot: this person is in the club right now.
  final bool present;

  /// Who this is, for screen readers. Leave it out when the name is next to it.
  final String? label;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final words = [?label, if (present) 'in the club now'].join(', ');
    return Semantics(
      label: words.isEmpty ? null : words,
      image: words.isEmpty ? null : true,
      child: Mono.unlessColour(
        k,
        SpringBuilder(
          to: present ? 1 : 0,
          mass: Mass.kg1,
          builder: (context, dot, _) => CustomPaint(
            size: Size.square(size),
            painter: _DiscPainter(
              look: look,
              size: size,
              night: k.isDark,
              pixelRatio: MediaQuery.devicePixelRatioOf(context),
              ring: ring,
              dot: dot,
              // Bright enough for the dark floor and for light cards.
              dotColor: const Color(0xFF2FB573),
            ),
          ),
        ),
      ),
    );
  }
}

/// A few people overlapping, then how many more there are. Someone added at the
/// end of [looks] springs into the row, and the count rolls.
class AvatarStack extends StatelessWidget {
  const AvatarStack({
    super.key,
    required this.looks,
    this.size = 30,
    this.max = 4,
    this.total,
  });

  final List<AvatarLook> looks;
  final double size;

  /// Most portraits to show before counting the rest.
  final int max;

  /// How many people there are, when that is more than the [looks] given.
  final int? total;

  /// How far each person is from the last, as a share of [size].
  static const _step = .7;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final shown = looks.take(max).toList();
    final people = math.max(total ?? 0, looks.length);
    final more = people - shown.length;
    final tail = more > 0 || shown.isEmpty ? 0.0 : size * (1 - _step);
    return Semantics(
      label: people == 1 ? '1 person' : '$people people',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Mono.unlessColour(
            k,
            SpringBuilder(
              to: shown.length.toDouble(),
              builder: (context, count, _) => CustomPaint(
                size: Size(math.max(0, count * size * _step + tail), size),
                painter: _StackPainter(
                  looks: shown,
                  count: count,
                  night: k.isDark,
                  pixelRatio: MediaQuery.devicePixelRatioOf(context),
                  cutLast: more > 0,
                ),
              ),
            ),
          ),
          if (more > 0)
            MediaQuery.withNoTextScaling(
              child: Container(
                height: size,
                constraints: BoxConstraints(minWidth: size),
                padding: EdgeInsets.symmetric(horizontal: size * .2),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: k.isDark ? k.raised : k.sunken,
                  borderRadius: BorderRadius.circular(size / 2),
                ),
                child: RollingNumber(
                  more,
                  format: (n) => '+$n',
                  rollIn: false,
                  mass: Mass.kg5,
                  style: KType.micro
                      .size((size * .37).clamp(10.5, 14))
                      .tint(k.ink),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A portrait that is alive: it breathes, blinks now and then, and nods with a
/// smile when you tap it. New hair, hats and colours spring into place.
///
/// Made for 72 px and up. Use [PersonAvatar] in lists.
class LivingAvatar extends StatefulWidget {
  const LivingAvatar({
    super.key,
    required this.look,
    this.size = 120,
    this.label,
    this.onTap,
    this.inColour = false,
  });

  final AvatarLook look;
  final double size;

  /// Keeps its colours in the new user's app too, for choosing them.
  final bool inColour;

  /// Who this is, for screen readers.
  final String? label;

  /// Runs along with the nod, for example to open the profile.
  final VoidCallback? onTap;

  @override
  State<LivingAvatar> createState() => _LivingAvatarState();
}

class _LivingAvatarState extends State<LivingAvatar>
    with SingleTickerProviderStateMixin {
  final _life = _Life();
  late final Ticker _ticker = createTicker(_life.tick);
  late AvatarLook _was = widget.look;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Motion.reduced(context)) {
      _ticker.stop();
      _life.rest();
    } else if (!_ticker.isActive) {
      _life.wake();
      _ticker.start();
    }
  }

  @override
  void didUpdateWidget(LivingAvatar old) {
    super.didUpdateWidget(old);
    if (old.look == widget.look) return;
    _was = old.look;
    if (_ticker.isActive) _life.change(old.look, widget.look);
  }

  /// Says hello.
  void nod() {
    if (_ticker.isActive) _life.nod();
  }

  void _tap() {
    Haptics.fire(Haptic.light);
    nod();
    widget.onTap?.call();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _life.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: widget.label,
    image: true,
    button: widget.onTap != null,
    onTap: widget.onTap == null ? null : _tap,
    excludeSemantics: true,
    child: GestureDetector(
      onTap: _tap,
      child: RepaintBoundary(
        child: _tinted(
          context.k,
          CustomPaint(
            size: Size.square(widget.size),
            painter: _LivingPainter(
              life: _life,
              look: widget.look,
              was: _was,
              night: context.k.isDark,
            ),
          ),
        ),
      ),
    ),
  );

  Widget _tinted(KPalette k, Widget child) =>
      widget.inColour ? child : Mono.unlessColour(k, child);
}

/// Lets a person draw themselves: the portrait on top, a row of choices for
/// every feature below. Each choice shows what you would look like with it, and
/// Shuffle deals a new person like a slot machine.
///
/// The rows scroll sideways and run to the edges of the screen, whether or not
/// the parent has side gutters.
class AvatarEditor extends StatefulWidget {
  const AvatarEditor({
    super.key,
    required this.value,
    required this.onChanged,
    this.padding,
  });

  final AvatarLook value;

  /// Called for every choice, and once when a shuffle has come to rest.
  final ValueChanged<AvatarLook> onChanged;

  /// Side gutters of the titles and rows. By default those of a [KScreen], or
  /// none when the parent has them already.
  final EdgeInsets? padding;

  @override
  State<AvatarEditor> createState() => _AvatarEditorState();
}

class _AvatarEditorState extends State<AvatarEditor>
    with TickerProviderStateMixin {
  static const _portraitSize = 164.0;

  /// Room for the plate around the portrait and a gap in between.
  static const _frame = _FramePainter.rim + 5;

  final _portrait = GlobalKey<_LivingAvatarState>();
  final _rng = math.Random();

  /// Runs once per shuffle.
  late final AnimationController _reels = AnimationController(
    vsync: this,
    duration: _Spin.length,
  )..addListener(_followReels);

  /// How far the plate around the portrait has rolled, in turns.
  late final AnimationController _plate = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );
  _Spin? _spin;

  /// The hair under a head covering, to bring back when it comes off.
  int? _hairBelow;

  /// The look that [feature] builds its choices on.
  AvatarLook _baseFor(_Feature feature) => widget.value.copyWith(
    hair: feature == _Feature.extras && widget.value.extra == 5
        ? _hairBelow
        : null,
  );

  void _choose(_Feature feature, int index) {
    final now = widget.value;
    final next = feature.pick(_baseFor(feature), index);
    if (next == now) return;
    if (now.extra != 5) _hairBelow = now.hair;
    if (!Motion.reduced(context)) {
      // The plate rolls on by one notch.
      final notch = (_plate.value * 12).round();
      _plate.springTo(
        (index > feature.indexOf(now) ? notch + 1 : notch - 1) / 12,
        mass: Mass.kg15,
      );
    }
    widget.onChanged(next);
  }

  Future<void> _shuffle() async {
    if (_spin != null) return;
    final next = _Spin.stranger(_rng, not: widget.value);
    _hairBelow = next.hair;
    if (Motion.reduced(context)) return widget.onChanged(next);
    setState(() {
      _spin = _Spin(_rng, from: widget.value, to: next, plate: _plate.value);
    });
    await _reels.forward(from: 0);
    if (!mounted) return;
    setState(() => _spin = null);
    widget.onChanged(next);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _portrait.currentState?.nod(),
    );
  }

  void _followReels() {
    final spin = _spin;
    if (spin == null) return;
    final seconds = _Spin.seconds(_reels.value);
    _plate.value = spin.plate + spin.at(_Strip.hair, seconds) / 6;
    if (spin.landed(seconds) case final strip?) {
      Haptics.fire(strip == _Strip.hair ? Haptic.heavy : Haptic.medium);
    }
  }

  @override
  void dispose() {
    _reels.dispose();
    _plate.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final padded = box.maxWidth < MediaQuery.sizeOf(context).width;
      final auto = padded ? EdgeInsets.zero : KScreen.pagePadding(context);
      return _build(context, widget.padding ?? auto);
    },
  );

  Widget _build(BuildContext context, EdgeInsets gutter) {
    final k = context.k;
    final spin = _spin;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: RepaintBoundary(
            child: CustomPaint(
              painter: _FramePainter(_plate, k.accent, k.onAccent),
              child: Padding(
                padding: const EdgeInsets.all(_frame),
                child: spin == null
                    ? LivingAvatar(
                        key: _portrait,
                        look: widget.value,
                        size: _portraitSize,
                        inColour: true,
                        label: 'Your portrait',
                      )
                    : CustomPaint(
                        size: const Size.square(_portraitSize),
                        painter: _ReelPainter(_reels, spin, night: k.isDark),
                      ),
              ),
            ),
          ),
        ),
        const V(Gap.lg),
        Center(
          child: KButton(
            'Shuffle',
            icon: Ph.shuffle,
            kind: KButtonKind.tonal,
            size: KButtonSize.medium,
            onPressed: _shuffle,
          ),
        ),
        for (final feature in _Feature.all) ...[
          const V(Gap.lg),
          _FeatureRow(
            feature: feature,
            base: _baseFor(feature),
            chosen: feature.indexOf(widget.value),
            padding: gutter,
            onPick: spin == null ? (i) => _choose(feature, i) : null,
          ),
        ],
      ],
    );
  }
}

/// One thing that can be changed about a portrait.
class _Feature {
  const _Feature(this.title, this.names, this.view, this.indexOf, this.pick);

  final String title;

  /// What each choice is called.
  final List<String> names;

  /// The part of the portrait its previews zoom in on.
  final Rect view;
  final int Function(AvatarLook look) indexOf;
  final AvatarLook Function(AvatarLook look, int index) pick;

  static final all = [skin, hair, hairColor, shirt, beard, extras];

  static final skin = _Feature(
    'Skin',
    const ['Tone 1', 'Tone 2', 'Tone 3', 'Tone 4', 'Tone 5', 'Tone 6'],
    const Rect.fromLTRB(23, 17, 77, 71),
    (l) => l.skin,
    (l, i) => l.copyWith(skin: i),
  );

  static final hair = _Feature(
    'Hair',
    const [
      'Shaved',
      'Short',
      'Side part',
      'Curly',
      'Afro',
      'Bob',
      'Long',
      'Bun',
      'Ponytail',
      'Locs',
    ],
    const Rect.fromLTRB(6, 0, 94, 88),
    (l) => l.hair,
    // A head covering would hide it, so choosing hair takes that off.
    (l, i) => l.copyWith(hair: i, extra: l.extra == 5 ? 0 : null),
  );

  static final hairColor = _Feature(
    'Hair colour',
    const ['Black', 'Dark brown', 'Chestnut', 'Copper', 'Blond', 'Silver'],
    const Rect.fromLTRB(16, 2, 84, 70),
    (l) => l.hairColor,
    (l, i) => l.copyWith(hairColor: i),
  );

  static final shirt = _Feature(
    'Shirt',
    const ['White', 'Green', 'Yellow', 'Blue', 'Red', 'Purple', 'Orange'],
    const Rect.fromLTRB(20, 44, 80, 104),
    (l) => l.top,
    (l, i) => l.copyWith(top: i),
  );

  static final beard = _Feature(
    'Facial hair',
    const ['None', 'Stubble', 'Short beard', 'Full beard', 'Moustache'],
    const Rect.fromLTRB(24, 32, 76, 84),
    (l) => l.beard,
    (l, i) => l.copyWith(beard: i),
  );

  static final extras = _Feature(
    'Extras',
    const [
      'None',
      'Glasses',
      'Headband',
      'Cap',
      'Headphones',
      'Hijab',
      'Turban',
    ],
    const Rect.fromLTRB(12, 0, 88, 76),
    (l) => _Artist.coverOf(l) == _Cover.turban ? 6 : l.extra,
    (l, i) => switch (i) {
      5 => l.copyWith(extra: 5, beard: 0, hair: math.max(1, l.hair)),
      6 => l.copyWith(extra: 5, hair: l.beard == 0 ? 0 : null),
      _ => l.copyWith(extra: i),
    },
  );
}

/// The title of a [_Feature], what is chosen, and a strip of previews.
class _FeatureRow extends StatefulWidget {
  const _FeatureRow({
    required this.feature,
    required this.base,
    required this.chosen,
    required this.padding,
    required this.onPick,
  });

  final _Feature feature;

  /// The look every preview is a variation of.
  final AvatarLook base;
  final int chosen;
  final EdgeInsets padding;
  final ValueChanged<int>? onPick;

  @override
  State<_FeatureRow> createState() => _FeatureRowState();
}

class _FeatureRowState extends State<_FeatureRow>
    with SingleTickerProviderStateMixin {
  static const _tile = 56.0;
  static const _gap = 14.0;
  final _scroll = ScrollController();

  /// Carries the row along. A row that scrolls itself ignores taps until it has
  /// stopped, and this one should not.
  late final AnimationController _slide = AnimationController.unbounded(
    vsync: this,
  )..addListener(() => _scroll.jumpTo(_slide.value));

  @override
  void initState() {
    super.initState();
    _centre(slide: false);
  }

  @override
  void didUpdateWidget(_FeatureRow old) {
    super.didUpdateWidget(old);
    if (old.chosen != widget.chosen) _centre(slide: !Motion.reduced(context));
  }

  /// Puts the chosen preview in the middle, once the row has been laid out.
  void _centre({required bool slide}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final at = _scroll.position;
      final middle =
          widget.padding.left + widget.chosen * (_tile + _gap) + _tile / 2;
      final to = (middle - at.viewportDimension / 2).clamp(
        0.0,
        at.maxScrollExtent,
      );
      _slide.value = slide ? at.pixels : to;
      if (slide) _slide.springTo(to, mass: Mass.kg15);
    });
  }

  @override
  void dispose() {
    _slide.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final feature = widget.feature;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: widget.padding,
          child: Row(
            children: [
              Semantics(
                header: true,
                child: Text(feature.title, style: KType.strong.tint(k.ink)),
              ),
              const H(Gap.sm),
              Flexible(
                child: CrossFade(
                  duration: Motion.fast,
                  layoutBuilder: (child, leaving) => Stack(
                    alignment: AlignmentDirectional.centerStart,
                    children: [...leaving, ?child],
                  ),
                  child: Text(
                    feature.names[widget.chosen],
                    key: ValueKey(widget.chosen),
                    style: KType.caption.tint(k.muted),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
        ),
        const V(Gap.md),
        Listener(
          // A finger on the row takes over.
          onPointerDown: (_) => _slide.stop(),
          child: SingleChildScrollView(
            controller: _scroll,
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            padding: widget.padding,
            child: Row(
              spacing: _gap,
              children: [
                for (final (i, name) in feature.names.indexed)
                  _Choice(
                    look: feature.pick(widget.base, i),
                    view: feature.view,
                    size: _tile,
                    label: '${feature.title}, $name',
                    selected: i == widget.chosen,
                    onTap: widget.onPick == null
                        ? null
                        : () => widget.onPick!(i),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// A preview of one choice. The chosen one gets a ring around it.
class _Choice extends StatelessWidget {
  const _Choice({
    required this.look,
    required this.view,
    required this.size,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final AvatarLook look;
  final Rect view;
  final double size;
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Pressable(
      onTap: onTap,
      label: label,
      selected: selected,
      haptic: Haptic.select,
      scale: .9,
      radius: size / 2,
      child: SpringBuilder(
        to: selected ? 1 : 0,
        builder: (context, v, _) => CustomPaint(
          size: Size.square(size),
          painter: _ChoicePainter(
            stamp: _Stamp(
              look,
              size: size,
              night: k.isDark,
              pixelRatio: MediaQuery.devicePixelRatioOf(context),
              view: view,
            ),
            ring: k.accent,
            chosen: v,
          ),
        ),
      ),
    );
  }
}

class _ChoicePainter extends CustomPainter {
  _ChoicePainter({
    required this.stamp,
    required this.ring,
    required this.chosen,
  });

  final _Stamp stamp;
  final Color ring;

  /// 0 when plain, 1 when ringed. May pass 1 briefly.
  final double chosen;

  /// How far outside the preview the middle of the ring is.
  static const _reach = 4.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (chosen > .01) {
      canvas.drawCircle(
        size.center(Offset.zero),
        size.width / 2 + _reach * chosen,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5 * math.min(chosen, 1)
          ..color = ring,
      );
    }
    stamp.paint(canvas, Offset.zero & size);
  }

  @override
  bool shouldRepaint(_ChoicePainter old) =>
      old.stamp != stamp || old.ring != ring || old.chosen != chosen;
}

/// The plate around the portrait. It rolls on a notch with every choice and
/// spins with the reels.
class _FramePainter extends CustomPainter {
  _FramePainter(this.turns, this.color, this.onColor) : super(repaint: turns);

  final Animation<double> turns;
  final Color color;
  final Color onColor;

  /// How thick the plate is.
  static const rim = 17.0;

  @override
  void paint(Canvas canvas, Size size) {
    final middle = Rect.fromCircle(
      center: Offset.zero,
      radius: (size.shortestSide - rim) / 2,
    );
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.translate(size.width / 2, size.height / 2);
    canvas.drawOval(
      middle,
      line
        ..strokeWidth = rim
        ..color = color,
    );
    canvas.rotate(turns.value * 2 * math.pi);
    line
      ..strokeWidth = rim * .32
      ..color = onColor.withValues(alpha: .36);
    for (var i = 0; i < 3; i++) {
      canvas.drawArc(
        middle,
        i * 2 * math.pi / 3 - math.pi / 2 - .3,
        .6,
        false,
        line,
      );
    }
  }

  @override
  bool shouldRepaint(_FramePainter old) =>
      old.turns != turns || old.color != color || old.onColor != onColor;
}

// -----------------------------------------------------------------------------
// The slot machine
// -----------------------------------------------------------------------------

/// The portrait cut into three strips that slide like reels. They stop from the
/// shirt up, so the hair is the last surprise.
enum _Strip {
  hair(0, 35.4, 1.25, 1),
  face(35.4, 68, .9, -1),
  shirt(68, 100, .58, 1);

  const _Strip(this.top, this.bottom, this.brakes, this.direction);

  final double top;
  final double bottom;

  /// When it starts to stop, in seconds.
  final double brakes;

  /// 1 slides to the left, -1 to the right.
  final int direction;
}

/// One shuffle: who goes past, and where each strip is when.
class _Spin {
  _Spin(
    math.Random rng, {
    required this.from,
    required this.to,
    required this.plate,
  }) : _crowd = [for (var i = 0; i < 9; i++) stranger(rng, not: from)];

  final AvatarLook from;
  final AvatarLook to;

  /// Where the plate around the portrait was at the start, in turns.
  final double plate;
  final List<AvatarLook> _crowd;
  final Set<_Strip> _landed = {};

  static const length = Duration(milliseconds: 1680);

  static double seconds(double progress) =>
      progress * length.inMilliseconds / 1000;

  /// Faces per second at full speed, and how long it takes to get there.
  static const _speed = 9.5;
  static const _rampUp = .16;

  /// Anyone at all, but not [not].
  static AvatarLook stranger(math.Random rng, {required AvatarLook not}) {
    int some(int count, double chance) =>
        rng.nextDouble() < chance ? 1 + rng.nextInt(count - 1) : 0;
    while (true) {
      final look = AvatarLook(
        skin: rng.nextInt(AvatarLook.skins),
        hair: rng.nextInt(AvatarLook.hairs),
        hairColor: rng.nextInt(AvatarLook.hairColors),
        top: rng.nextInt(AvatarLook.tops),
        beard: some(AvatarLook.beards, .3),
        extra: some(AvatarLook.extras, .45),
      );
      if (look != not) return look;
    }
  }

  static double _cruise(double seconds) => seconds < _rampUp
      ? _speed * seconds * seconds / (2 * _rampUp)
      : _speed * (seconds - _rampUp / 2);

  /// The last face of every strip, and the spring that stops on it.
  static final Map<_Strip, (int, SpringSimulation)> _stops = {
    for (final strip in _Strip.values) strip: _stopFor(strip),
  };

  static (int, SpringSimulation) _stopFor(_Strip strip) {
    final from = _cruise(strip.brakes);
    final last = (from + .7).ceil();
    return (
      last,
      SpringSimulation(
        Mass.kg5.spring,
        from,
        last.toDouble(),
        _speed,
        snapToEnd: true,
      ),
    );
  }

  /// How many faces [strip] has passed after [seconds].
  double at(_Strip strip, double seconds) => seconds < strip.brakes
      ? _cruise(seconds)
      : _stops[strip]!.$2.x(seconds - strip.brakes);

  /// Who is at [index] on [strip].
  AvatarLook who(_Strip strip, int index) => switch (index) {
    <= 0 => from,
    _ when index >= _stops[strip]!.$1 => to,
    _ => _crowd[(index * 2 + strip.index * 3) % _crowd.length],
  };

  /// A strip that has just come to rest. Reports each one once.
  _Strip? landed(double seconds) {
    for (final strip in _Strip.values) {
      if (seconds > strip.brakes + .12 && _landed.add(strip)) return strip;
    }
    return null;
  }
}

class _ReelPainter extends CustomPainter {
  _ReelPainter(this.progress, this.spin, {required this.night})
    : super(repaint: progress);

  final Animation<double> progress;
  final _Spin spin;
  final bool night;

  /// Distance between two faces on a strip.
  static const _pitch = 92.0;

  @override
  void paint(Canvas canvas, Size size) {
    final seconds = _Spin.seconds(progress.value);
    final wall = Paint()..color = _wall(night: night);
    canvas.scale(size.shortestSide / 100);
    canvas.clipPath(_Art.disc);
    for (final strip in _Strip.values) {
      final at = spin.at(strip, seconds);
      // The strips part a little while they move. At rest they overlap and have
      // hard edges, or a hairline would show between them.
      final open = math.min(seconds / .16, (strip.brakes + .2 - seconds) / .2);
      final gap = 1.2 * open.clamp(0, 1) - .4;
      canvas.save();
      canvas.clipRect(
        Rect.fromLTRB(0, strip.top + gap, 100, strip.bottom - gap),
        doAntiAlias: false,
      );
      canvas.drawPaint(wall);
      for (final i in [at.floor(), at.floor() + 1]) {
        canvas.save();
        canvas.translate((i - at) * _pitch * strip.direction, 0);
        canvas.drawPicture(_Portrait.of(spin.who(strip, i)).figure);
        canvas.restore();
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ReelPainter old) =>
      old.progress != progress || old.spin != spin || old.night != night;
}

// -----------------------------------------------------------------------------
// Stills
// -----------------------------------------------------------------------------

/// The wall behind everyone. Cool and mid-toned, so all skin and hair colours
/// stand out from it.
Color _wall({required bool night}) =>
    night ? const Color(0xFF66727F) : const Color(0xFFD3DCE6);

class _DiscPainter extends CustomPainter {
  _DiscPainter({
    required this.look,
    required this.size,
    required this.night,
    required this.pixelRatio,
    required this.ring,
    required this.dot,
    required this.dotColor,
  });

  final AvatarLook look;

  /// The size at rest. While it flies between screens it is painted at others.
  final double size;
  final bool night;
  final double pixelRatio;
  final Color? ring;

  /// Size of the presence dot, 0 for none and 1 for full size.
  final double dot;
  final Color dotColor;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final c = size.center(Offset.zero);
    canvas.save();
    if (dot > .01) {
      // The dot sits in a notch on the edge, so it works on any background.
      final r = (s * .1).clamp(3.5, 7.0) * dot;
      final at = c + Offset.fromDirection(math.pi / 4, s / 2 - r * .3);
      canvas.drawCircle(at, r, Paint()..color = dotColor);
      final notch = Rect.fromCircle(center: at, radius: r + 1 + s * .02);
      canvas.clipPath(_around(notch, within: Offset.zero & size));
    }
    var disc = Rect.fromCircle(center: c, radius: s / 2);
    if (ring case final color?) {
      final line = (s * .048).clamp(1.5, 3.0);
      canvas.drawCircle(
        c,
        (s - line) / 2,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = line
          ..color = color,
      );
      disc = disc.deflate(line * 2);
    }
    _Stamp(
      look,
      size: this.size * disc.width / s,
      night: night,
      pixelRatio: pixelRatio,
    ).paint(canvas, disc);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_DiscPainter old) =>
      old.look != look ||
      old.size != size ||
      old.night != night ||
      old.pixelRatio != pixelRatio ||
      old.ring != ring ||
      old.dot != dot ||
      old.dotColor != dotColor;
}

/// Everything [within] a rectangle except a round [hole].
Path _around(Rect hole, {required Rect within}) => Path()
  ..fillType = PathFillType.evenOdd
  ..addRect(within.expandToInclude(hole).inflate(1))
  ..addOval(hole);

class _StackPainter extends CustomPainter {
  _StackPainter({
    required this.looks,
    required this.count,
    required this.night,
    required this.pixelRatio,
    required this.cutLast,
  });

  final List<AvatarLook> looks;

  /// How many have arrived. Not whole while the last one is growing in.
  final double count;
  final bool night;
  final double pixelRatio;

  /// Whether something round follows and the last person makes room for it.
  final bool cutLast;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.height;
    final last = looks.length - 1;
    Rect disc(int i) => Rect.fromCircle(
      center: Offset(i * s * AvatarStack._step + s / 2, s / 2),
      radius: s / 2 * (i == last ? math.max(0, count - i) : 1),
    );
    for (final (i, look) in looks.indexed) {
      canvas.save();
      if (cutLast || i < last) {
        final next = disc(i + 1).inflate(s * .06);
        canvas.clipPath(_around(next, within: disc(i)));
      }
      _Stamp(
        look,
        size: s,
        night: night,
        pixelRatio: pixelRatio,
      ).paint(canvas, disc(i));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_StackPainter old) =>
      old.count != count ||
      old.night != night ||
      old.pixelRatio != pixelRatio ||
      old.cutLast != cutLast ||
      !listEquals(old.looks, looks);
}

/// A finished portrait on its wall. Small ones are kept as images, so a list
/// draws one textured square per person instead of thirty paths.
@immutable
class _Stamp {
  _Stamp(
    this.look, {
    required this.size,
    required this.night,
    required double pixelRatio,
    this.view = _Art.frame,
  }) : _pixels = (size * math.max(3, pixelRatio)).ceil();

  final AvatarLook look;

  /// The size it is made for. It can be painted a little larger or smaller.
  final double size;
  final bool night;

  /// The part of the portrait to show.
  final Rect view;
  final int _pixels;

  /// Larger portraits are drawn directly.
  static const _largest = 64;

  /// How many pixels to keep around, about 12 MB of them.
  static const _budget = 3000000;
  static int _kept = 0;

  /// Least recently used first.
  static final _images = <_Stamp, ui.Image>{};

  void paint(Canvas canvas, Rect disc) {
    if (size > _largest) {
      canvas.save();
      canvas.translate(disc.left, disc.top);
      _draw(canvas, disc.width);
      canvas.restore();
      return;
    }
    canvas.drawImageRect(
      _image(),
      Offset.zero & Size.square(_pixels.toDouble()),
      disc,
      Paint()..filterQuality = FilterQuality.medium,
    );
  }

  ui.Image _image() {
    final found = _images.remove(this);
    if (found != null) return _images[this] = found;
    final recorder = ui.PictureRecorder();
    _draw(Canvas(recorder), _pixels.toDouble());
    final picture = recorder.endRecording();
    final image = picture.toImageSync(_pixels, _pixels);
    picture.dispose();
    _kept += _pixels * _pixels;
    while (_kept > _budget) {
      final oldest = _images.keys.first;
      _images.remove(oldest)!.dispose();
      _kept -= oldest._pixels * oldest._pixels;
    }
    return _images[this] = image;
  }

  void _draw(Canvas canvas, double width) {
    canvas.clipPath(Path()..addOval(Offset.zero & Size.square(width)));
    canvas.drawPaint(Paint()..color = _wall(night: night));
    canvas.scale(width / view.width);
    canvas.translate(-view.left, -view.top);
    // Any smaller and fine features turn to noise.
    final fine = size * 100 / view.width >= 34;
    canvas.drawPicture(_Portrait.of(look, fine: fine).figure);
  }

  @override
  bool operator ==(Object other) =>
      other is _Stamp &&
      other.look == look &&
      other.size == size &&
      other.night == night &&
      other.view == view &&
      other._pixels == _pixels;

  @override
  int get hashCode => Object.hash(look, size, night, view, _pixels);
}

// -----------------------------------------------------------------------------
// Life
// -----------------------------------------------------------------------------

/// What makes a portrait alive. One clock drives its breath, its blinks and
/// every spring, so the picture repaints once per frame.
class _Life extends ChangeNotifier {
  final _rng = math.Random();
  double _now = 0;
  double _blinkAt = 0;
  double _glanceAt = 0;
  double _glanceTo = 0;
  double _smiledAt = double.negativeInfinity;

  /// -1 when breathed out, 1 when full.
  double breath = 0;

  /// 0 when the eyes are open, 1 when shut.
  double lids = 0;

  /// -1 looks left, 1 looks right.
  double glance = 0;

  /// 1 is a big smile with the eyes shut.
  double joy = 0;

  /// 1 is chin down.
  final nodding = _Spring(0);

  /// How far loose hair is behind the head, for a tail that swings.
  double swing = 0;
  double _trail = 0;

  /// How far new hair, a new beard and a new extra have come, 0 to 1.
  final hair = _Spring(1);
  final beard = _Spring(1);
  final extra = _Spring(1);

  /// How far an extra that was taken off has gone.
  final gone = _Spring(1);

  /// How hard the new extra lands on the head. Zero once it has.
  double _weight = 0;

  /// How far the new look has replaced the old one.
  final wash = _Spring(1);
  _Sweep? _sweep;

  /// Whether everything changes in the wash, or only the colours.
  bool washesAll = false;

  /// The part that shows the new look. Null when the two fade into each other.
  Rect? get washed => switch (_sweep) {
    (final from, :final start, :final end) => Rect.fromCircle(
      center: from,
      radius: start + (end - start) * wash.value,
    ),
    null => null,
  };

  late final _springs = [nodding, hair, beard, extra, gone, wash];

  /// Starts the clock again from zero.
  void wake() {
    _now = 0;
    _blinkAt = 1 + _rng.nextDouble() * 2;
    _glanceAt = 3 + _rng.nextDouble() * 3;
    _smiledAt = double.negativeInfinity;
  }

  /// Puts everything where it ends up, for people who asked for less motion.
  void rest() {
    breath = lids = glance = joy = swing = _trail = _weight = 0;
    for (final spring in _springs) {
      spring.settle();
    }
    notifyListeners();
  }

  void nod() {
    _dip(22);
    _smiledAt = _now;
  }

  void _dip(double speed) => nodding.go(_now, _neck, to: 0, speed: speed);

  /// Loose enough for the head to come up a little too far.
  static final _neck = SpringDescription.withDurationAndBounce(
    duration: const Duration(milliseconds: 470),
    bounce: .6,
  );

  /// Hair weighs next to nothing, so it overshoots.
  static final _fluff = SpringDescription.withDurationAndBounce(
    duration: const Duration(milliseconds: 440),
    bounce: .42,
  );

  /// Springs in whatever is different between two looks.
  void change(AvatarLook from, AvatarLook to) {
    final cover = _Artist.coverOf(to);
    washesAll = cover != _Artist.coverOf(from);
    if (washesAll) {
      for (final spring in [hair, beard, extra, gone]) {
        spring.settle();
      }
      // Cloth is drawn down over the head, and lifted off it.
      return _wash(
        cover == _Cover.none
            ? (const Offset(50, 170), start: 66, end: 172)
            : (const Offset(50, -12), start: 0, end: 124),
      );
    }
    final uncapped = from.extra == 3 && to.extra != 3;
    if (from.hair != to.hair || uncapped) hair.go(_now, _fluff, from: 0);
    if (from.beard != to.beard) beard.go(_now, _fluff, from: 0);
    if (from.extra != to.extra) {
      gone.go(_now, Mass.kg5.spring, from: 0);
      extra.go(_now, Mass.kg15.spring, from: 0);
      _weight = switch (to.extra) {
        3 => 11,
        4 => 8,
        0 => 0,
        _ => 4,
      };
    }
    switch ((
      from.skin != to.skin,
      from.hairColor != to.hairColor,
      from.top != to.top,
    )) {
      case (false, false, false):
        break;
      case (false, true, false):
        _wash((const Offset(50, 8), start: 0, end: 96));
      case (false, false, true):
        _wash((const Offset(50, 86), start: 0, end: 56));
      default:
        _wash(null);
    }
  }

  void _wash(_Sweep? sweep) {
    _sweep = sweep;
    wash.go(_now, Mass.kg15.spring, from: 0);
  }

  void tick(Duration elapsed) {
    final passed = elapsed.inMicroseconds / 1e6 - _now;
    _now += passed;
    for (final spring in _springs) {
      spring.tick(_now);
    }
    if (wash.value > 1) wash.settle();
    if (_weight > 0 && extra.value > .96) {
      _dip(_weight);
      _weight = 0;
    }

    // In is quicker than out.
    final phase = _now * 2 * math.pi / 4.4;
    breath = math.sin(phase + .4 * math.sin(phase));

    _trail += (nodding.value - _trail) * (1 - math.exp(-9 * passed));
    swing = nodding.value - _trail + .1 * math.sin(phase - 1);

    final blink = (_now - _blinkAt) / .17;
    lids = switch (blink) {
      < 0 || >= 1 => 0,
      < .4 => blink / .4,
      _ => (1 - blink) / .6,
    };
    if (blink >= 1) {
      // Now and then twice in a row.
      final again = _rng.nextInt(5) == 0 ? .1 : 2.2 + 3.6 * _rng.nextDouble();
      _blinkAt = _now + again;
    }

    if (_now >= _glanceAt) {
      final back = _glanceTo != 0;
      _glanceTo = back ? 0 : (_rng.nextBool() ? 1 : -1);
      _glanceAt = _now + (back ? 4 + 4 * _rng.nextDouble() : .9);
    }
    glance += (_glanceTo - glance) * (1 - math.exp(-16 * passed));

    final smile = _now - _smiledAt;
    joy = _ease(smile / .12) * (1 - _ease((smile - .62) / .2));
    notifyListeners();
  }

  static double _ease(double t) => Curves.easeInOut.transform(t.clamp(0, 1));
}

/// A circle that grows around a point, from one radius to another.
typedef _Sweep = (Offset from, {double start, double end});

/// A spring that runs on someone else's clock.
class _Spring {
  _Spring(this.value) : _end = value;

  double value;
  double _end;
  double _since = 0;
  SpringSimulation? _run;

  /// Springs to [to], from [from] or else from wherever it is now.
  void go(
    double now,
    SpringDescription spring, {
    double? from,
    double to = 1,
    double speed = 0,
  }) {
    if (from != null) value = from;
    _end = to;
    _since = now;
    _run = SpringSimulation(spring, value, to, speed, snapToEnd: true);
  }

  void tick(double now) {
    final run = _run;
    if (run == null) return;
    final t = now - _since;
    if (run.isDone(t)) {
      settle();
    } else {
      value = run.x(t);
    }
  }

  void settle() {
    _run = null;
    value = _end;
  }
}

class _LivingPainter extends CustomPainter {
  _LivingPainter({
    required this.life,
    required this.look,
    required this.was,
    required this.night,
  }) : super(repaint: life);

  final _Life life;
  final AvatarLook look;

  /// The look before this one, for what is on its way out.
  final AvatarLook was;
  final bool night;

  @override
  void paint(Canvas canvas, Size size) {
    final wall = Paint()..color = _wall(night: night);
    canvas.scale(size.shortestSide / 100);
    canvas.clipPath(_Art.disc);
    canvas.drawPaint(wall);
    if (life.wash.value >= 1) return _person(canvas, look);

    _person(
      canvas,
      life.washesAll
          ? was
          : look.copyWith(
              skin: was.skin,
              hairColor: was.hairColor,
              top: was.top,
            ),
    );
    if (life.washed case final area?) {
      // The wall stops short of the edge, or a light line would run along it.
      if (life.washesAll) canvas.drawOval(area.deflate(1), wall);
      canvas.clipPath(Path()..addOval(area));
      return _person(canvas, look);
    }
    canvas.saveLayer(
      _Art.frame,
      Paint()..color = Color.fromRGBO(0, 0, 0, life.wash.value),
    );
    _person(canvas, look);
    canvas.restore();
  }

  void _person(Canvas canvas, AvatarLook look) {
    final p = _Portrait.of(look);
    // Hair keeps its shape until the cap is down.
    final hair = look.extra == 3 && life.extra.value < .84
        ? _Portrait.of(look.copyWith(extra: was.extra))
        : p;
    final breath = life.breath;
    final nod = life.nodding.value;
    // The face slides over the head, which makes the head look round.
    final face = Offset(life.glance * .5, nod * 1.9);

    void onHead(Offset by, VoidCallback draw) {
      canvas.save();
      canvas.translate(by.dx, by.dy + nod * 1.9 - breath * .55);
      draw();
      canvas.restore();
    }

    onHead(Offset.zero, () {
      if (hair.artist.style.hangsFrom case final knot?) {
        canvas.translate(knot.dx, knot.dy);
        canvas.rotate(life.swing * -.14);
        canvas.translate(-knot.dx, -knot.dy);
      }
      _grow(canvas, hair.back);
    });
    _stretch(
      canvas,
      p.body,
      at: const Offset(50, 130),
      x: 1 + breath * .005,
      y: 1 + breath * .013,
    );
    onHead(Offset.zero, () {
      canvas.drawPicture(p.head);
      canvas.clipPath(_Art.face.path);
      _arrive(canvas, p.brimShadow, look.extra);
    });
    onHead(
      face * .4,
      () => _stretch(
        canvas,
        p.beard,
        at: const Offset(50, 50),
        y: .25 + .75 * life.beard.value,
      ),
    );
    onHead(face, () {
      canvas.drawPicture(p.face);
      _stretch(
        canvas,
        p.mouth,
        at: const Offset(50, 56),
        x: 1 + .14 * life.joy,
        y: 1 + .3 * life.joy,
      );
      canvas.translate(life.glance * .6, 0);
      p.artist.eyes(canvas, shut: life.lids, joy: life.joy);
    });
    onHead(face, () => _arrive(canvas, p.glasses, look.extra));
    onHead(face * .25, () => _grow(canvas, hair.hair));
    onHead(face * .25, () {
      _arrive(canvas, p.over, look.extra);
      if (life.gone.value >= 1 || was.extra == look.extra) return;
      final old = _Portrait.of(was);
      canvas.translate(0, -90 * life.gone.value);
      canvas.drawPicture(old.glasses);
      canvas.drawPicture(old.over);
    });
  }

  /// Hair springs out from the skull, so it never shows a bald spot.
  void _grow(Canvas canvas, ui.Picture picture) {
    final away = 1 - life.hair.value;
    _stretch(
      canvas,
      picture,
      at: const Offset(50, 28),
      x: 1 - .1 * away,
      y: 1 - .3 * away,
    );
  }

  /// Extras drop onto the head, each in its own way.
  void _arrive(Canvas canvas, ui.Picture picture, int extra) {
    final away = 1 - life.extra.value;
    final (height, turn, wide) = switch (extra) {
      1 => (16.0, -.1, .1),
      2 => (5.0, 0.0, .3),
      3 => (46.0, -.3, 0.0),
      _ => (58.0, 0.0, .16),
    };
    canvas.save();
    canvas.translate(50, 30 - height * away);
    canvas.rotate(turn * away);
    canvas.scale(1 + wide * away, 1);
    canvas.translate(-50, -30);
    canvas.drawPicture(picture);
    canvas.restore();
  }

  void _stretch(
    Canvas canvas,
    ui.Picture picture, {
    required Offset at,
    double x = 1,
    double y = 1,
  }) {
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.scale(x, y);
    canvas.translate(-at.dx, -at.dy);
    canvas.drawPicture(picture);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LivingPainter old) =>
      old.life != life ||
      old.look != look ||
      old.was != was ||
      old.night != night;
}

// -----------------------------------------------------------------------------
// Artwork
// -----------------------------------------------------------------------------

/// One look in layers that can move apart. Each layer is recorded once, in a
/// square of 100 by 100, and the latest looks are kept.
class _Portrait {
  _Portrait._(AvatarLook look, {required bool fine})
    : artist = _Artist(look, fine: fine);

  static _Portrait of(AvatarLook look, {bool fine = true}) {
    final key = (look, fine);
    final found = _portraits.remove(key) ?? _Portrait._(look, fine: fine);
    if (_portraits.length >= _keep) _portraits.remove(_portraits.keys.first);
    return _portraits[key] = found;
  }

  static const _keep = 160;

  /// Least recently used first.
  static final _portraits = <(AvatarLook, bool), _Portrait>{};

  final _Artist artist;

  /// Hair behind the shoulders.
  late final back = _record(artist.back);
  late final body = _record(artist.body);
  late final head = _record(artist.head);

  /// What a cap throws on the forehead. Has to be clipped to the face.
  late final brimShadow = _record(artist.brimShadow);
  late final beard = _record(artist.beard);
  late final face = _record(artist.face);
  late final mouth = _record(artist.mouth);
  late final glasses = _record(artist.glasses);
  late final hair = _record(artist.hair);

  /// Whatever is worn over the hair.
  late final over = _record(artist.over);

  /// The whole person at rest.
  late final figure = _record((canvas) {
    [back, body, head].forEach(canvas.drawPicture);
    canvas.save();
    canvas.clipPath(_Art.face.path);
    canvas.drawPicture(brimShadow);
    canvas.restore();
    [beard, face, mouth].forEach(canvas.drawPicture);
    artist.eyes(canvas);
    [glasses, hair, over].forEach(canvas.drawPicture);
  });

  static ui.Picture _record(void Function(Canvas canvas) draw) {
    final recorder = ui.PictureRecorder();
    draw(Canvas(recorder));
    return recorder.endRecording();
  }
}

/// What covers the hair.
enum _Cover { none, hijab, turban }

/// Draws one look, layer by layer. The light comes from the upper left.
class _Artist {
  _Artist(this.look, {required this.fine})
    : _skin = _skins[look.skin],
      _hair = _hairTones[look.hairColor],
      _shirt = _clothTone(Plate.values[look.top].fill);

  final AvatarLook look;

  /// Whether there is room for small features.
  final bool fine;
  final _Skin _skin;
  final _Tone _hair;
  final _Tone _shirt;

  /// A beard or a shaved head gets a turban as its covering, others a hijab.
  static bool wearsTurban(AvatarLook look) => look.beard > 0 || look.hair == 0;

  static _Cover coverOf(AvatarLook look) => look.extra != 5
      ? _Cover.none
      : wearsTurban(look)
      ? _Cover.turban
      : _Cover.hijab;

  bool get _covered => look.extra == 5;
  bool get _capped => look.extra == 3;

  _HairStyle get style {
    final style = _HairStyle.all[look.hair];
    return _capped ? style.underCap ?? style : style;
  }

  static Paint _fill(Color color) => Paint()..color = color;

  static Paint _line(
    Color color,
    double width, [
    StrokeCap cap = StrokeCap.round,
  ]) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = cap
    ..strokeJoin = StrokeJoin.round;

  void _form(Canvas c, _Form form, _Tone tone) {
    c.drawPath(form.path, _fill(tone.shade));
    c.drawPath(form.lit, _fill(tone.base));
  }

  /// A line that is left out when the portrait is small.
  void _detail(Canvas c, Path? path, Color color, [double width = 1.1]) {
    if (fine && path != null) c.drawPath(path, _line(color, width));
  }

  void _ropes(Canvas c, List<Path> ropes, Color color) {
    for (final rope in ropes) {
      c.drawPath(rope, _line(_hair.shade, 5.1));
      c.drawPath(rope, _line(color, 3.9));
    }
  }

  /// The soft shadow something casts on the forehead.
  void _shadow(Canvas c, Path path) {
    c.save();
    c.clipPath(_Art.face.path);
    c.drawPath(path.shift(const Offset(1.1, 2.3)), _fill(_skin.shade));
    c.restore();
  }

  void back(Canvas c) {
    if (_covered) return;
    for (final form in style.back) {
      _form(c, form, _hair);
    }
    _detail(c, style.backLight, _hair.light);
    _detail(c, style.backDark, _hair.shade);
    _ropes(c, style.backRopes, _hair.shade);
  }

  void body(Canvas c) {
    c.drawPath(_Art.neck, _fill(_skin.base));
    c.save();
    c.clipPath(_Art.neck);
    // The chin throws a shadow on it.
    c.drawPath(_Art.face.path.shift(const Offset(2, 6.5)), _fill(_skin.shade));
    c.restore();
    c.drawPath(_Art.shirt, _fill(_shirt.base));
    c.drawPath(_Art.shirtShade, _fill(_shirt.shade.withValues(alpha: .4)));
    c.drawPath(_Art.collar, _line(_shirt.shade, 3.1, StrokeCap.butt));
  }

  void head(Canvas c) {
    c.drawPath(_Art.ear, _fill(_skin.base));
    c.drawPath(_Art.farEar, _fill(_skin.shade));
    _detail(c, _Art.earFold, _skin.shade, 1.4);
    c.drawPath(_Art.face.path, _fill(_skin.shade));
    c.drawPath(_Art.face.lit, _fill(_skin.base));
  }

  void beard(Canvas c) {
    if (_covered && look.beard > 1) {
      c.drawPath(_Art.sideburn, _fill(_hair.base));
      c.drawPath(_Art.farSideburn, _fill(_hair.shade));
    }
    switch (look.beard) {
      case 1:
        c.save();
        c.clipPath(_Art.face.path);
        c.drawPath(
          _Art.shortBeard.path,
          Paint()
            ..shader = ui.Gradient.linear(
              const Offset(0, 45),
              const Offset(0, 59),
              [
                _hair.shade.withValues(alpha: 0),
                _hair.shade.withValues(alpha: .3),
              ],
            ),
        );
        c.restore();
      case 2:
        _form(c, _Art.shortBeard, _hair);
      case 3:
        _form(c, _Art.fullBeard, _hair);
        _detail(c, _Art.beardLight, _hair.light);
    }
  }

  void face(Canvas c) {
    // Brows that would vanish take the darker tone.
    final faint = look.hairColor > 3 || look.skin > 3;
    final brow = faint ? _hair.shade : _hair.base;
    _detail(c, _Art.brows, brow, 1.65);
    _detail(c, _Art.nose, _skin.line.withValues(alpha: .7), 1.3);
  }

  void mouth(Canvas c) {
    if (look.beard == 2 || look.beard == 3) {
      final lips = Color.lerp(_skin.lip, _skin.base, .2)!;
      return c.drawPath(_Art.lips, _fill(lips));
    }
    c.drawPath(_Art.smile, _line(_skin.line, fine ? 1.65 : 2.2));
    if (look.beard == 4) c.drawPath(_Art.moustache, _fill(_hair.base));
  }

  /// [shut] closes the eyes for a blink. [joy] turns them into smiling arcs.
  void eyes(Canvas c, {double shut = 0, double joy = 0}) {
    const ink = Color(0xFF17120F);
    final r = fine ? 1.9 : 2.4;
    final open = (1 - math.max(shut, joy * 2)).clamp(.14, 1.0);
    final arch = joy * 2 - 1;
    for (final x in const [41.7, 58.3]) {
      if (arch > 0) {
        c.drawPath(
          Path()
            ..moveTo(x - 2.7, 44.7)
            ..quadraticBezierTo(x, 44.7 - 4.2 * arch, x + 2.7, 44.7),
          _line(ink, 1.7),
        );
        continue;
      }
      c.drawOval(
        Rect.fromCenter(
          center: Offset(x, 44),
          width: r * 2,
          height: r * 2.3 * open,
        ),
        _fill(ink),
      );
      if (fine && open > .6) {
        c.drawCircle(
          Offset(x - .55, 43.1),
          .55,
          _fill(const Color(0xE6FFFFFF)),
        );
      }
    }
  }

  void glasses(Canvas c) {
    if (look.extra != 1) return;
    // Black frames would vanish on deep skin, so those are gold.
    final frame = Color(look.skin > 3 ? 0xFFDDB768 : 0xFF26292E);
    final wire = _line(frame, fine ? 1.65 : 2.6);
    for (final x in const [41.3, 58.7]) {
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(x, 44.4), width: 13.4, height: 10.9),
          const Radius.circular(4.9),
        ),
        wire,
      );
    }
    c.drawPath(_Art.glassesArms, wire);
  }

  void hair(Canvas c) {
    if (_covered) return;
    if (look.hair == 0) {
      return c.drawPath(_Art.scalp, _fill(_hair.base.withValues(alpha: .17)));
    }
    c.save();
    // A cap hides everything above its brim.
    if (_capped) c.clipRect(const Rect.fromLTRB(0, 28, 100, 100));
    if (style.front case final front?) {
      _shadow(c, front.path);
      _form(c, front, _hair);
    }
    _ropes(c, style.ropes, _hair.base);
    _detail(c, style.light, _hair.light);
    _detail(c, style.dark, _hair.shade);
    if (style.tie case final tie?) c.drawPath(tie, _line(_shirt.base, 2.6));
    c.restore();
  }

  void over(Canvas c) => switch (look.extra) {
    2 => _headband(c),
    3 => _cap(c),
    4 => _headphones(c),
    5 => wearsTurban(look) ? _turban(c) : _hijab(c),
    _ => null,
  };

  static const _white = Color(0xFFF2F4F5);

  void _headband(Canvas c) {
    final stripe = look.top == 0 ? _deepCloth[0] : _shirt.base;
    c.drawPath(_Art.band, _fill(_white));
    c.drawPath(_Art.bandStripe, _line(stripe, 1.65, StrokeCap.butt));
  }

  void brimShadow(Canvas c) {
    if (!_capped) return;
    c.drawPath(_Art.brim.shift(const Offset(1.1, 3.3)), _fill(_skin.shade));
  }

  void _cap(Canvas c) {
    final cloth = _clothTone(_deepCloth[look.top]);
    _form(c, _Art.cap, cloth);
    _detail(c, _Art.capSeams, cloth.shade, 1);
    // The club's badge is a small plate.
    c.drawCircle(const Offset(50, 16.3), 4.3, _fill(_white));
    c.drawCircle(const Offset(50, 16.3), 1.2, _fill(cloth.base));
    c.drawPath(_Art.brim, _fill(cloth.shade));
    _detail(c, _Art.brimEdge, cloth.base, 1);
  }

  void _headphones(Canvas c) {
    // White ones on dark hair, black ones on light hair.
    final white = look.hair == 0 ? look.skin > 2 : look.hairColor < 4;
    final (shell, pad) = white
        ? (const Color(0xFFE9EDF0), const Color(0xFFBFC7CF))
        : (const Color(0xFF30353C), const Color(0xFF1C1F24));
    c.drawPath(_Art.phonesBand, _line(shell, 3.8));
    void part(double x, double width, double height, Color color) {
      final box = Rect.fromCenter(
        center: Offset(x, 44.5),
        width: width,
        height: height,
      );
      c.drawRRect(
        RRect.fromRectAndRadius(box, Radius.circular(width * .45)),
        _fill(color),
      );
    }

    for (final side in const [-1.0, 1.0]) {
      final x = 50 + side * 22.6;
      part(x - side * 2.2, 7, 13, pad);
      part(x + side * .4, 8, 15.4, side < 0 ? shell : pad);
      part(x + side * 1.3, 2.5, 7.6, _shirt.base);
    }
  }

  /// Pale cloth on deep skin and deep cloth on pale skin.
  _Tone get _cover =>
      _clothTone((look.skin > 3 ? _paleCloth : _deepCloth)[look.top]);

  void _turban(Canvas c) {
    final cloth = _cover;
    _shadow(c, _Art.turban.path);
    c.drawPath(_Art.turbanPeak, _fill(_white));
    _form(c, _Art.turban, cloth);
    _detail(c, _Art.turbanFolds, cloth.shade, 1.2);
  }

  void _hijab(Canvas c) {
    final cloth = _cover;
    c.drawPath(_Art.hijabBand, _fill(cloth.shade));
    _form(c, _Art.hijab, cloth);
    _detail(c, _Art.hijabFolds, cloth.shade, 1.2);
  }
}

typedef _Skin = ({Color base, Color shade, Color line, Color lip});
typedef _Tone = ({Color base, Color shade, Color light});

_Tone _clothTone(Color color) => (
  base: color,
  shade: Color.lerp(color, const Color(0xFF10131A), .2)!,
  light: Color.lerp(color, const Color(0xFFFFFFFF), .2)!,
);

/// From the lightest to the deepest.
const List<_Skin> _skins = [
  (
    base: Color(0xFFF6D8C4),
    shade: Color(0xFFE5B59A),
    line: Color(0xFFBC7D63),
    lip: Color(0xFFC9786A),
  ),
  (
    base: Color(0xFFEDBF9D),
    shade: Color(0xFFD69C77),
    line: Color(0xFFA76A48),
    lip: Color(0xFFBC6C58),
  ),
  (
    base: Color(0xFFD59D75),
    shade: Color(0xFFB97B54),
    line: Color(0xFF8A5334),
    lip: Color(0xFFA45746),
  ),
  (
    base: Color(0xFFB57950),
    shade: Color(0xFF965F3A),
    line: Color(0xFF683D23),
    lip: Color(0xFF8A4638),
  ),
  (
    base: Color(0xFF905E40),
    shade: Color(0xFF70462E),
    line: Color(0xFF43271A),
    lip: Color(0xFF6A3630),
  ),
  (
    base: Color(0xFF6A4430),
    shade: Color(0xFF4E3021),
    line: Color(0xFF27140E),
    lip: Color(0xFF8A4F42),
  ),
];

/// Black, dark brown, chestnut, copper, blond, silver.
const List<_Tone> _hairTones = [
  (base: Color(0xFF282320), shade: Color(0xFF181412), light: Color(0xFF4A413C)),
  (base: Color(0xFF45302A), shade: Color(0xFF30201B), light: Color(0xFF6B4D42)),
  (base: Color(0xFF7E4E31), shade: Color(0xFF623A23), light: Color(0xFFA26D48)),
  (base: Color(0xFFB9592B), shade: Color(0xFF97431D), light: Color(0xFFD97C48)),
  (base: Color(0xFFDDB267), shade: Color(0xFFC0924A), light: Color(0xFFF1D293)),
  (base: Color(0xFFC2C7CC), shade: Color(0xFF9FA6AD), light: Color(0xFFE2E6E9)),
];

/// Cloth for caps and head coverings, one to go with each shirt.
const _deepCloth = [
  Color(0xFF3E4752),
  Color(0xFF1B5E40),
  Color(0xFFC08A1A),
  Color(0xFF1E4596),
  Color(0xFFA02A26),
  Color(0xFF583684),
  Color(0xFFB0531A),
];
const _paleCloth = [
  Color(0xFFE2E7EB),
  Color(0xFFA6D2BA),
  Color(0xFFF4D88E),
  Color(0xFFABC3F0),
  Color(0xFFEFACA6),
  Color(0xFFCBB3E8),
  Color(0xFFF7BF98),
];

/// A filled shape and the part of it the light reaches. What is left is a rim
/// of shade on the lower right.
class _Form {
  /// [over] is what the shape lies on. Edges between the two stay unshaded.
  _Form(this.path, {double rim = 3.4, Path? over})
    : lit = Path.combine(
        PathOperation.intersect,
        path,
        (over == null ? path : Path.combine(PathOperation.union, path, over))
            .shift(Offset(-rim, -rim * .44)),
      );

  /// Hair that lies on the head.
  _Form.onHead(String data) : this(_svg(data), over: _Art.face.path);

  _Form.inShade(String data) : path = _svg(data), lit = Path();

  _Form.flat(String data) : this(_svg(data), rim: 0);

  final Path path;
  final Path lit;
}

/// How one hair style is drawn.
class _HairStyle {
  _HairStyle({
    this.back = const [],
    this.backLight,
    this.backDark,
    this.backRopes = const [],
    this.front,
    this.light,
    this.dark,
    this.ropes = const [],
    this.tie,
    this.hangsFrom,
    this.underCap,
  });

  /// Behind the shoulders.
  final List<_Form> back;
  final Path? backLight;
  final Path? backDark;
  final List<Path> backRopes;

  /// Over the forehead and the sides of the face.
  final _Form? front;
  final Path? light;
  final Path? dark;
  final List<Path> ropes;

  /// What holds it together, in the colour of the shirt.
  final Path? tie;

  /// Where it is tied, when the part behind the head can swing.
  final Offset? hangsFrom;

  /// What is left of it under a cap, unless that is simply the lower part.
  final _HairStyle? underCap;

  /// In the order of [AvatarLook.hair].
  static final all = [
    shaved,
    short,
    sidePart,
    curly,
    afro,
    bob,
    long,
    bun,
    ponytail,
    locs,
  ];

  /// Only a shadow on the scalp. See [_Art.scalp].
  static final shaved = _HairStyle();

  static final short = _HairStyle(
    front: _Form.onHead(
      'M30.7 41.8C28.6 34.2 28.4 25.9 31.9 20.3C33.4 17 36.1 15 38.1 14.4'
      'C40.4 10.9 45.1 9 49.1 9.7C52.9 7.9 59 8.7 61.9 11.3'
      'C66.4 12 69.9 16.1 70.4 21.1C72.1 27.2 71.3 35.3 69.3 41.8'
      'C67.8 40.3 67.5 37.7 67.2 34.9C67 31.6 66.1 29 64.1 27'
      'C59.9 28.1 55.2 27.7 51.6 25.9C47.5 27.7 42.8 27.7 39.5 25.7'
      'C36.6 26.1 34.3 28.3 33.2 31.6C32.9 34.9 32.8 39.2 30.7 41.8Z',
    ),
    light: _svg(
      'M36.1 22.9C37.7 18.3 41 15 45.5 13.7'
      'M42.8 22.7C44.8 18.5 48.4 15.5 53.4 14.4',
    ),
    dark: _svg(
      'M52.9 23.1C55.6 19.6 59.4 17.6 63.4 17.6'
      'M61.2 24.4C63 22 65.5 20.9 67.9 21.1',
    ),
  );

  static final sidePart = _HairStyle(
    front: _Form.onHead(
      'M30.7 42.9C28.4 34.9 28 25.5 32.1 19.2C34.3 15.7 37.5 13.1 41 11.5'
      'C47.1 7.6 58.3 7.2 65 11.8C71.3 16.1 73.1 24 71.7 31.4'
      'C71.2 36 70.4 39.9 69.3 42.9C67.8 40.5 67.4 37.5 67.1 34.2'
      'C66.8 30.5 65.5 28.1 62.8 26.6C54.9 27.2 45.1 24.8 40.4 17.2'
      'C39.9 21.8 37.2 25.9 33.9 28.5C33 31.2 33 35.3 32.8 37.9'
      'C32.5 40.3 31.9 41.8 30.7 42.9Z',
    ),
    light: _svg(
      'M45.1 17.4C49.6 21.6 56.3 23.5 63 22.9'
      'M46.2 12.8C52.2 16.3 60.1 17.6 66.8 16.6',
    ),
    dark: _svg('M40.4 17.2C40.1 15 40.6 13.1 41.7 11.5'),
  );

  static final curly = _HairStyle(
    front: _Form(
      _circles(const [
        (32.8, 28.3, 4.6),
        (33.4, 21.1, 6),
        (38.8, 14.6, 6.9),
        (47.1, 10.9, 7.1),
        (55.8, 11.1, 6.9),
        (63.2, 15.5, 6.6),
        (67.2, 22.2, 5.7),
        (67.7, 29.2, 4.4),
        (39.2, 24.4, 5.7),
        (48, 23.7, 6),
        (56.7, 23.5, 5.7),
        (63.4, 25.1, 5.1),
        (50, 18.9, 12.2),
      ]),
      over: _Art.face.path,
    ),
    light: _svg(
      'M34.1 17.2C35.4 13.9 38.4 12.2 41 12.4'
      'M42.8 8.7C44.8 6.7 48.2 6.5 50.4 8'
      'M36.1 24C36.6 21.6 38.8 20.3 41 20.7'
      'M45.5 20.7C46.9 18.9 49.6 18.5 51.3 19.8',
    ),
    dark: _svg(
      'M53.1 16.3C55.4 18.5 59 18.5 61 16.1'
      'M58.3 25.3C60.5 26.4 63 25.5 64.1 23.5'
      'M44 16.6C45.5 18.5 48.4 18.9 50.4 17.6'
      'M64.3 19.6C66.1 20.9 68.6 20.5 69.9 18.9',
    ),
    underCap: _HairStyle(
      back: _puffs(const [
        (29.6, 33, 4.6),
        (27.2, 38.4, 4.4),
        (28.2, 44, 4),
        (31, 38, 5),
      ]),
      front: short.front,
    ),
  );

  static final afro = _HairStyle(
    back: [
      _Form(
        Path.combine(
          PathOperation.union,
          Path()..addOval(const Rect.fromLTRB(24, 6.4, 76, 55.4)),
          _circles([
            for (var i = 0; i < 22; i++)
              (
                50 + 23.5 * math.cos(i * math.pi / 11),
                30.9 + 21.8 * math.sin(i * math.pi / 11),
                6 + i % 3 * .55,
              ),
          ]),
        ),
        rim: 4.4,
      ),
    ],
    backLight: _svg(
      'M28.3 20.5C28.9 17.6 31.4 15.9 33.9 16.1'
      'M37 10.9C38.4 8.5 41.3 7.6 43.5 8.7'
      'M24.7 31.8C24.5 29.4 26 27.2 28 26.8'
      'M41.5 17.4C42.6 15.2 45.1 14.4 47.3 15.2'
      'M49.3 7.8C51.1 6.1 53.8 6.1 55.6 7.6',
    ),
    backDark: _svg(
      'M61.6 14.8C63.7 16.6 66.8 16.3 68.4 14.4'
      'M68.4 25.7C70.6 26.8 73.3 25.9 74.2 23.7'
      'M70.4 37C72.4 38.6 75.3 38.1 76.7 36.2'
      'M54.9 19.8C56.7 21.3 59.4 21.3 61.2 19.6',
    ),
    front: _afroLine,
    underCap: _HairStyle(
      back: _puffs(const [
        (26.5, 32, 6),
        (23.1, 38.6, 6.2),
        (23.8, 45.8, 6),
        (28, 51, 5.1),
        (29.8, 40.8, 7.7),
      ]),
      front: _afroLine,
    ),
  );

  /// The hairline that joins an afro to the forehead.
  static final _afroLine = _Form.flat(
    'M29.4 42.9C26.5 30.9 29.4 20 36.6 15.7C43.3 11.3 56.7 11.3 63.4 15.7'
    'C70.6 20 73.5 30.9 70.6 42.9C68.6 41.4 67.7 37.5 67 34.2'
    'C65.5 28.5 59.4 25.1 50 25.1C40.6 25.1 34.5 28.5 33 34.2'
    'C32.3 37.5 31.4 41.4 29.4 42.9Z',
  );

  static final bob = _HairStyle(
    back: [
      _Form.inShade(
        'M26.9 37.5C26 50.6 25.8 59.3 27.4 66.3C34.3 70.2 65.7 70.2 72.6 66.3'
        'C74.2 59.3 74 50.6 73.1 37.5Z',
      ),
    ],
    front: _Form.onHead(
      'M27.2 65.6C24.9 54.9 24.9 44 26 34.2C26.9 18.5 36.3 8.9 50 8.9'
      'C63.7 8.9 73.1 18.5 74 34.2C75.1 44 75.1 54.9 72.8 65.6'
      'C70.8 66.9 67.9 66.9 65.7 65.8C67.7 57.8 68.4 48.4 67.5 39'
      'C67.2 35.7 66.6 33.1 65.7 31.4C55.6 33.8 44.4 33.8 34.3 31.4'
      'C33.4 33.1 32.8 35.7 32.5 39C31.6 48.4 32.3 57.8 34.3 65.8'
      'C32.1 66.9 29.2 66.9 27.2 65.6Z',
    ),
    light: _svg(
      'M37.2 27.7C37.5 21.8 40.6 16.3 46 14.2'
      'M44 28.3C44 24 45.7 20 48.9 17.9'
      'M29.2 41.8C28.7 48.4 28.9 53.8 29.8 59.3',
    ),
    dark: _svg('M62.8 27.7C62.5 22.9 60.8 18.5 57.4 16.1'),
  );

  static final long = _HairStyle(
    back: [
      _Form.inShade(
        'M28.7 35.3C24.2 50.6 23.1 70.2 25.4 89.8L74.6 89.8'
        'C76.9 70.2 75.8 50.6 71.3 35.3Z',
      ),
    ],
    front: _Form.onHead(
      'M46 16.1C41.7 21.8 36.1 26.1 33.9 33.8C32.1 40.3 32.8 48.4 33.2 54.9'
      'C33.6 62.5 36.1 68 35.4 76.7C35 85.4 31.4 92 27.2 98.5'
      'C21.8 94.8 19.8 85.4 21.1 76.7C22.2 68 25.1 61.5 24.9 52.7'
      'C24.2 41.8 24.9 32.7 28 24.8C31.6 15.2 40.4 8.7 50.7 8.7'
      'C61.2 8.7 69.3 15.2 72.2 24.8C75.1 32.7 75.8 41.8 75.1 52.7'
      'C74.9 61.5 77.8 68 78.9 76.7C80.2 85.4 78.2 94.8 72.8 98.5'
      'C68.6 92 65 85.4 64.6 76.7C63.9 68 66.4 62.5 66.8 54.9'
      'C67.2 48.4 67.9 40.3 66.1 33.8C63.4 25.5 54 22.9 46 16.1Z',
    ),
    light: _svg(
      'M32.1 28.8C29.4 35.3 28.7 44 29.2 52.7C29.4 61.5 26.9 68 26 76.7'
      'M52.2 13.9C59 15.7 65 20 68.4 27'
      'M40.6 16.3C37 18.9 34.3 22.2 32.8 25.5',
    ),
    dark: _svg(
      'M70.8 39.7C71.5 48.4 70.6 57.1 72.2 65.8C73.1 71.3 74.2 76.7 73.7 83.3',
    ),
  );

  static final bun = _HairStyle(
    back: [
      _Form(_circles(const [(50, 9.6, 8)])),
    ],
    backLight: _svg('M44.4 8.3C45.3 5.4 47.8 3.7 50.4 3.7'),
    front: _pulledBack,
    light: _pulledLight,
    dark: _pulledDark,
    tie: _svg('M44.2 13.9C47.5 15.5 52.5 15.5 55.8 13.9'),
    underCap: _HairStyle(front: _pulledBack),
  );

  static final ponytail = _HairStyle(
    back: [
      _Form(
        _svg(
          'M62.4 17C66 10.6 75 9.8 80.6 16.4C86.6 23.6 88 34 86.4 44'
          'C85.4 51 87 57 84.4 63.4C83.2 66 81 68 78.4 69'
          'C79.8 64.6 78.6 60.6 76.8 56.4C73.6 49 75.2 41.6 74.6 34.6'
          'C74.2 28.4 72 23.6 68.6 21Z',
        ),
      ),
    ],
    backLight: _svg('M71 15.8C77.4 17.4 80.4 25 80.2 33C80 41 79.2 48 81.6 55'),
    front: _pulledBack,
    light: _pulledLight,
    dark: _pulledDark,
    tie: _svg('M65 13.1C67.2 15 68.8 17.6 69.5 20.7'),
    hangsFrom: const Offset(67, 18),
    // Under a cap it is tied lower and comes out at the neck.
    underCap: _HairStyle(
      hangsFrom: const Offset(64, 54),
      back: [
        _Form(
          _svg(
            'M63.4 48.4C71.3 46.9 78.7 51.2 80.9 59.3C83.2 68 80 74.5 81.4 85.4'
            'L71.1 89.8C72 83.3 71.3 78.9 70.4 73C69.5 66.9 69.7 61.9 63.4 59.3Z',
          ),
        ),
      ],
      backLight: _svg(
        'M71.3 53.2C75.8 57.1 76.4 63.6 76 70.2C75.8 74.5 76 77.8 76.4 81.1',
      ),
      front: _pulledBack,
    ),
  );

  /// Smoothed back, for a bun or a ponytail.
  static final _pulledBack = _Form.onHead(
    'M31 41.2C28.9 34.2 28.9 25.9 32.5 20C36.3 13.9 42.6 10.9 50 10.9'
    'C57.4 10.9 63.7 13.9 67.5 20C71.1 25.9 71.1 34.2 69 41.2'
    'C67.7 38.6 67.2 34.9 66.1 31.6C63.9 26.4 58.3 23.3 50 23.3'
    'C41.7 23.3 36.1 26.4 33.9 31.6C32.8 34.9 32.3 38.6 31 41.2Z',
  );
  static final _pulledLight = _svg(
    'M34.8 27.7C36.6 21.6 40.8 16.8 46.6 13.9'
    'M41.5 23.3C43.3 19.4 45.5 16.6 48.4 14.6',
  );
  static final _pulledDark = _svg(
    'M65.2 27.7C63.4 21.6 59.2 16.8 53.4 13.9'
    'M58.5 23.3C56.7 19.4 54.5 16.6 51.6 14.6',
  );

  static final locs = _HairStyle(
    backRopes: _ropes(const [
      'M32.8 37.5C31.6 52.7 33.6 65.8 33 81.1',
      'M36.8 37.5C36.8 52.7 37.7 65.8 37.2 76.7',
      'M67.2 37.5C68.4 52.7 66.4 65.8 67 81.1',
      'M63.2 37.5C63.2 52.7 62.3 65.8 62.8 76.7',
    ]),
    front: _Form.onHead(
      'M31 38.6C28.7 27.7 31.4 17.2 39.5 12.4C45.7 8.9 54.3 8.9 60.5 12.4'
      'C68.6 17.2 71.3 27.7 69 38.6C67.2 33.6 64.1 29.8 59.6 26.6'
      'C55.6 23.7 52.7 20 50.7 15.2C48.7 20.5 44.8 24.2 40.6 27'
      'C35.9 30.1 32.8 33.6 31 38.6Z',
    ),
    // From the outside in, so the inner ones lie on top.
    ropes: _ropes(const [
      'M46 11.1C32.8 12.8 23.8 24.4 22.7 39.7C22 50.6 23.1 59.3 21.6 68.7',
      'M54 11.1C67.2 12.8 76.2 24.4 77.3 39.7C78 50.6 76.9 60.4 78.2 71.3',
      'M47.1 11.5C35.4 14.6 27.4 25.9 26.4 40.8C25.8 52.7 26.9 63.2 25.6 75',
      'M52.9 11.5C64.6 14.6 72.6 25.9 73.6 40.8C74.2 52.7 73.1 61.5 74.4 73',
      'M48.2 12.2C38.6 16.3 31.2 27.2 30.1 41.8C29.5 52.7 30.8 61.5 29.8 70.8',
      'M51.8 12.2C61.4 16.3 68.8 27.2 69.9 41.8C70.5 52.7 69.2 64.7 70.4 77.2',
      'M49.3 12.8C42.6 17.9 35.9 24.4 33.9 34.2C32.8 40.8 33.6 46.2 33 52.3',
      'M50.9 12.8C57.6 17.9 64.1 24.4 66.1 34.2C67.2 40.8 66.6 48.4 67.5 56',
    ]),
    light: _svg(
      'M39.7 16.1C33.6 20.5 29.4 27.7 27.6 36M43.3 16.3C38.8 20 35 25.1 33 30.5',
    ),
  );

  static List<Path> _ropes(List<String> data) => [
    for (final d in data) _svg(d),
  ];

  /// The same curls on both sides of the head.
  static List<_Form> _puffs(List<(double, double, double)> curls) {
    final left = _circles(curls);
    return [_Form(left), _Form(_mirror(left))];
  }
}

/// Every shape that does not depend on the hair style. The face is 39 wide, with
/// the eyes at 44 and the chin at 67.
abstract final class _Art {
  static const frame = Rect.fromLTWH(0, 0, 100, 100);
  static final disc = Path()..addOval(frame);

  static final face = _Form(
    _svg(
      'M50 16.2C61.9 16.2 69.5 24.4 69.5 36.9C69.5 45.1 68.6 51 65.5 56.4'
      'C62.2 62.1 56.3 66.9 50 66.9C43.7 66.9 37.8 62.1 34.5 56.4'
      'C31.4 51 30.5 45.1 30.5 36.9C30.5 24.4 38.1 16.2 50 16.2Z',
    ),
  );
  static final ear = _svg(
    'M32.1 37.9C28.3 36 25.6 38.4 26.3 42.9C26.8 47.1 29.2 49.7 32.1 48.8Z',
  );
  static final farEar = _mirror(ear);
  static final earFold = _svg('M28.9 41C28.3 42.7 28.7 44.9 30.3 46.2');
  static final neck = _svg(
    'M39.7 52.7L39.7 68C39.7 73 38.1 75.4 33.6 77.8L50 90.9L66.4 77.8'
    'C61.9 75.4 60.3 73 60.3 68L60.3 52.7Z',
  );

  static final shirt = _svg(
    'M-6 113.8C-4.9 96.3 3 87.2 16.4 83C25.4 80.4 32.5 78.9 36.3 75.4'
    'C39.2 82 44.2 84.8 50 84.8C55.8 84.8 60.8 82 63.7 75.4'
    'C67.5 78.9 74.6 80.4 83.6 83C97 87.2 104.9 96.3 106 113.8Z',
  );
  static final shirtShade = _svg(
    'M73.1 80.3C68.8 87.6 67.2 100.7 67.9 113.8L106 113.8'
    'C104.9 96.3 97 87.2 83.6 83C80 82 76.4 81.2 73.1 80.3Z',
  );
  static final collar = _svg(
    'M36.3 75.4C39.2 82 44.2 84.8 50 84.8C55.8 84.8 60.8 82 63.7 75.4',
  );

  static final brows = _svg(
    'M37.2 39C39.2 36.9 42.8 36.6 45.5 37.9'
    'M62.8 39C60.8 36.9 57.2 36.6 54.5 37.9',
  );
  static final nose = _svg(
    'M50.4 44C51.1 46.9 52.8 48.6 52.6 49.9C52.4 51.2 50.2 51.4 48.4 50.8',
  );
  static final smile = _svg('M44.4 56C46.6 59.3 53.4 59.3 55.6 56');

  /// The mouth of someone with a beard.
  static final lips = _svg(
    'M45.1 57.1C48 56.2 52 56.2 54.9 57.1C52.7 59.9 47.3 59.9 45.1 57.1Z',
  );

  static final scalp = _svg(
    'M31 39.1C30.1 24.8 38.4 16.2 50 16.2C61.6 16.2 69.9 24.8 69 39.1'
    'C67.5 38.1 66.8 35.3 66.1 32.7C65.2 29 61.9 27 57.8 25.7'
    'C52.9 24.2 47.1 24.2 42.2 25.7C38.1 27 34.8 29 33.9 32.7'
    'C33.2 35.3 32.5 38.1 31 39.1Z',
  );

  /// From the right sideburn, over the cheeks and lip, to the left one.
  static const _beardTop =
      'C67.7 46.9 65.6 51 61.9 52.7C58.5 54.5 56 52.7 53.8 52.2'
      'C52 51.9 50.7 52.5 50 52.7C49.3 52.5 48 51.9 46.2 52.2'
      'C44 52.7 41.5 54.5 38.1 52.7C34.4 51 32.3 46.9 30.7 41.4Z';
  static final shortBeard = _Form(
    _svg(
      'M30.7 41.4C31.2 50.6 32.5 55.4 34.5 58.2C37.9 64.5 44 68.4 50 68.4'
      'C56 68.4 62.1 64.5 65.5 58.2C67.5 55.4 68.8 50.6 69.3 41.4$_beardTop',
    ),
  );
  static final fullBeard = _Form(
    _svg(
      'M30.7 41.4C30.3 52.7 30.5 60.4 34.3 67.6C37.9 74.3 44 78.4 50 78.4'
      'C56 78.4 62.1 74.3 65.7 67.6C69.5 60.4 69.7 52.7 69.3 41.4$_beardTop',
    ),
  );
  static final beardLight = _svg(
    'M36.1 59.3C37.7 64.3 40.8 68.7 44.8 71.7'
    'M42.6 63C44 66.5 46.2 69.7 48.9 71.9',
  );

  /// Joins a beard to a turban.
  static final sideburn = _svg(
    'M30.6 31L33.7 31C33.2 37 33.1 43 33.7 48.6L31.2 48.6C30.6 43 30.4 37 30.6 31Z',
  );
  static final farSideburn = _mirror(sideburn);
  static final moustache = _svg(
    'M50 52.3C47.3 50.1 41.9 51.2 39.5 56.4C44 57.5 47.8 56.9 50 55.1'
    'C52.2 56.9 56 57.5 60.5 56.4C58.1 51.2 52.7 50.1 50 52.3Z',
  );

  static final glassesArms = _svg(
    'M48 43.3L52 43.3M34.6 42.9L30.5 41.6M65.4 42.9L69.5 41.6',
  );

  static final band = _svg(
    'M28.9 28.3C35.4 23.5 64.6 23.5 71.1 28.3L70.7 34.9'
    'C63.4 30.5 36.6 30.5 29.3 34.9Z',
  );
  static final bandStripe = _svg('M29.1 31.6C35.9 27 64.1 27 70.9 31.6');

  static final cap = _Form(
    _svg(
      'M28.5 29.8C27.2 15.7 35.9 5.7 50 5.7C64.1 5.7 72.8 15.7 71.5 29.8'
      'C63.4 25.9 36.6 25.9 28.5 29.8Z',
    ),
    rim: 4.4,
  );
  static final capSeams = _svg(
    'M50 5.9C42.2 10.2 38.6 17.4 38.4 26.4M50 5.9C57.8 10.2 61.4 17.4 61.6 26.4',
  );
  static final brim = _svg(
    'M24.9 35.3C26.9 27 37.9 23.5 50 23.5C62.1 23.5 73.1 27 75.1 35.3'
    'C68.4 31.6 59.6 30.1 50 30.1C40.4 30.1 31.6 31.6 24.9 35.3Z',
  );
  static final brimEdge = _svg(
    'M26.3 33.6C33.2 29.8 41 28.3 50 28.3C59 28.3 66.8 29.8 73.7 33.6',
  );

  static final phonesBand = _svg(
    'M28 40.8C26 18.3 36.3 7.2 50 7.2C63.7 7.2 74 18.3 72 40.8',
  );

  static final turban = _Form(
    _svg(
      'M30.3 41.4C28.7 41.2 27.4 39.7 26.5 37.5C22 28.8 22 17.6 29.6 10.2'
      'C35.7 4.3 43.3 2.2 50 2.2C56.7 2.2 64.3 4.3 70.4 10.2'
      'C78 17.6 78 28.8 73.5 37.5C72.6 39.7 71.3 41.2 69.7 41.4'
      'C68.4 33.1 60.8 26.6 50 21.6C39.2 26.6 31.6 33.1 30.3 41.4Z',
    ),
    rim: 4.4,
  );
  static final turbanFolds = _svg(
    'M27.6 36.4C29.2 24 41 12.8 61.9 5.6M24.7 27.7C29.2 16.3 39.5 8.3 52.9 2.9'
    'M72.4 36.4C70.8 24.8 61.9 17.2 52.2 12.4M75.3 27.7C72 18.3 65.2 12 58.3 8.5'
    'M30.5 35.7C34.3 26.6 42.6 20.7 50 17.2',
  );

  /// The cloth that shows where a turban's folds meet.
  static final turbanPeak = _svg(
    'M50 20L59.4 27.5C54.9 26.1 45.1 26.1 40.6 27.5Z',
  );

  /// The opening of a hijab, and the edge of the under-scarf inside it.
  static final _hijabOpening = _svg(
    'M50 20.7C62.8 20.7 69 28.8 69 40.3C69 54 61 66.4 50 67.6'
    'C39 66.4 31 54 31 40.3C31 28.8 37.2 20.7 50 20.7Z',
  );
  static final hijabBand = Path.combine(
    PathOperation.difference,
    _hijabOpening,
    _svg(
      'M50 23.7C60.8 23.7 66.4 30.5 66.4 41.2C66.4 53.8 59.9 65.6 50 66.9'
      'C40.1 65.6 33.6 53.8 33.6 41.2C33.6 30.5 39.2 23.7 50 23.7Z',
    ),
  );
  static final hijab = _Form(
    Path.combine(
      PathOperation.difference,
      _svg(
        'M50 7.4C65.2 7.4 74 17.9 74.2 32.7C74.4 45.1 73.5 55.6 69.7 64.1'
        'C72.8 72.4 85.8 76.7 98.2 85.4L106 113.8L-6 113.8L1.8 85.4'
        'C14.2 76.7 27.2 72.4 30.3 64.1C26.5 55.6 25.6 45.1 25.8 32.7'
        'C26 17.9 34.8 7.4 50 7.4Z',
      ),
      _hijabOpening,
    ),
    rim: 4.4,
    over: _hijabOpening,
  );
  static final hijabFolds = _svg(
    'M32.8 61.5C38.8 72.4 51.1 77.8 67.9 76.3M30.5 68C37.7 80 54.5 87 76.9 85.4'
    'M68.4 62.5C65 69.7 59 74.1 51.8 75.2M20.9 81.1C32.1 89.8 45.5 94.8 61.2 95.7',
  );
}

/// One path made of circles, each given as x, y and radius.
Path _circles(List<(double, double, double)> circles) {
  final path = Path();
  for (final (x, y, r) in circles) {
    path.addOval(Rect.fromCircle(center: Offset(x, y), radius: r));
  }
  return path;
}

/// The same path on the other side of the face.
Path _mirror(Path path) => path.transform(
  (Matrix4.diagonal3Values(-1, 1, 1)..setTranslationRaw(100, 0, 0)).storage,
);

final _command = RegExp('([MLCZ])([^MLCZ]*)');

/// Reads SVG path data. These drawings only use absolute M, L, C and Z.
Path _svg(String data) {
  final path = Path();
  for (final m in _command.allMatches(data)) {
    final n = [
      for (final v in m[2]!.split(' '))
        if (v.isNotEmpty) double.parse(v),
    ];
    switch (m[1]) {
      case 'M':
        path.moveTo(n[0], n[1]);
      case 'L':
        path.lineTo(n[0], n[1]);
      case 'C':
        path.cubicTo(n[0], n[1], n[2], n[3], n[4], n[5]);
      case 'Z':
        path.close();
    }
  }
  return path;
}
