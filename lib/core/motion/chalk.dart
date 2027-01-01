import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../haptics.dart';
import '../theme/palette.dart';
import 'springs.dart';

/// The app's applause: a clap of chalk dust. Sits above everything and draws
/// nothing until someone calls [ChalkLayerState.clap].
class ChalkLayer extends StatefulWidget {
  const ChalkLayer({super.key, required this.child});

  final Widget child;

  static ChalkLayerState? maybeOf(BuildContext context) =>
      context.findAncestorStateOfType<ChalkLayerState>();

  /// Claps chalk from the middle of the widget that owns [context].
  static void clapFrom(BuildContext context, {double power = 1}) {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    maybeOf(context)
        ?.clap(box.localToGlobal(box.size.center(Offset.zero)), power: power);
  }

  @override
  State<ChalkLayer> createState() => ChalkLayerState();
}

class ChalkLayerState extends State<ChalkLayer>
    with SingleTickerProviderStateMixin {
  final _dust = _Dust();
  final _rng = math.Random();
  late final Ticker _ticker = createTicker(_tick);
  Duration _last = Duration.zero;

  /// Throws chalk from a point in global coordinates. [power] 1 suits a button,
  /// 2 fills the screen.
  void clap(Offset at, {double power = 1}) {
    Haptics.fire(power > 1.3 ? Haptic.heavy : Haptic.medium);
    if (Motion.reduced(context)) return;
    final k = context.k;
    final box = context.findRenderObject();
    final origin = box is RenderBox ? box.globalToLocal(at) : at;
    const white = Color(0xFFFFFFFF);
    final accent = k.accent;
    final pale = Color.lerp(accent, white, k.isDark ? .55 : .5)!;
    // White dust shows on rubber. On chalk-coloured pages it takes the role's
    // colour instead, like coloured powder.
    final puffs = k.isDark ? [white, white, pale] : [pale, white, accent];
    final solids = k.isDark
        ? [white, pale, accent]
        : [accent, pale, Color.lerp(accent, k.ink, .45)!];

    void add(_Kind kind, int count) {
      for (var i = 0; i < count; i++) {
        final angle = -math.pi / 2 + (_rng.nextDouble() - .5) * math.pi * 1.9;
        final burst = math.pow(_rng.nextDouble(), 1.5).toDouble();
        final (speed, size, life) = switch (kind) {
          _Kind.puff => (60 + 430 * burst, 9 + 22 * _rng.nextDouble(), .9),
          _Kind.speck => (120 + 980 * burst, .7 + 1.7 * burst, 1.0),
          _Kind.chunk => (200 + 620 * burst, 2.6 + 3.4 * burst, 1.1),
        };
        final tones = kind == _Kind.puff ? puffs : solids;
        _dust.grains.add(
          _Grain(
            at: origin + Offset.fromDirection(angle, _rng.nextDouble() * 14),
            v: Offset.fromDirection(angle, speed * math.sqrt(power)),
            size: size * (kind == _Kind.puff ? math.sqrt(power) : 1),
            life: life * (.55 + _rng.nextDouble() * .6),
            spin: (_rng.nextDouble() - .5) * 16,
            color: tones[_rng.nextInt(tones.length)],
            kind: kind,
          ),
        );
      }
    }

    add(_Kind.puff, (34 * power).round());
    add(_Kind.speck, (110 * power).round());
    add(_Kind.chunk, (16 * power).round());
    if (!_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _tick(Duration now) {
    final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, .034);
    _last = now;
    for (final g in _dust.grains) {
      g.age += dt;
      final (slow, fall, grow) = switch (g.kind) {
        _Kind.puff => (4.6, 30.0, 34.0),
        _Kind.speck => (4.0, 260.0, 0.0),
        _Kind.chunk => (2.0, 1250.0, 0.0),
      };
      g.v = g.v * math.exp(-slow * dt) + Offset(0, fall * dt);
      g.at += g.v * dt;
      g.turn += g.spin * dt;
      g.size += grow * dt;
    }
    _dust.grains.removeWhere((g) => g.age >= g.life);
    _dust.changed();
    if (_dust.grains.isEmpty) _ticker.stop();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _dust.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    textDirection: TextDirection.ltr,
    fit: StackFit.expand,
    children: [
      widget.child,
      IgnorePointer(
        child: RepaintBoundary(
          child: CustomPaint(painter: _DustPainter(_dust)),
        ),
      ),
    ],
  );
}

enum _Kind { puff, speck, chunk }

class _Grain {
  _Grain({
    required this.at,
    required this.v,
    required this.size,
    required this.life,
    required this.spin,
    required this.color,
    required this.kind,
  });

  Offset at;
  Offset v;
  double size;
  double turn = 0;
  double age = 0;
  final double life;
  final double spin;
  final Color color;
  final _Kind kind;
}

class _Dust extends ChangeNotifier {
  final List<_Grain> grains = [];

  void changed() => notifyListeners();
}

class _DustPainter extends CustomPainter {
  _DustPainter(this.dust) : super(repaint: dust);

  final _Dust dust;

  static ui.Image? _puff;
  static const _puffSize = 64.0;

  /// One soft round puff, drawn once and stamped for every grain.
  static ui.Image get puff => _puff ??= (() {
    final recorder = ui.PictureRecorder();
    const c = Offset(_puffSize / 2, _puffSize / 2);
    Canvas(recorder).drawCircle(
      c,
      _puffSize / 2,
      Paint()
        ..shader = ui.Gradient.radial(
          c,
          _puffSize / 2,
          const [Color(0xCCFFFFFF), Color(0x66FFFFFF), Color(0x00FFFFFF)],
          const [0, .45, 1],
        ),
    );
    return recorder.endRecording().toImageSync(
      _puffSize.toInt(),
      _puffSize.toInt(),
    );
  })();

  @override
  void paint(Canvas canvas, Size size) {
    if (dust.grains.isEmpty) return;
    final transforms = <RSTransform>[];
    final colors = <Color>[];
    for (final g in dust.grains) {
      if (g.kind != _Kind.puff) continue;
      transforms.add(
        RSTransform.fromComponents(
          rotation: 0,
          scale: g.size / (_puffSize / 2),
          anchorX: _puffSize / 2,
          anchorY: _puffSize / 2,
          translateX: g.at.dx,
          translateY: g.at.dy,
        ),
      );
      final fade = 1 - g.age / g.life;
      colors.add(g.color.withValues(alpha: .5 * fade * fade));
    }
    if (transforms.isNotEmpty) {
      canvas.drawAtlas(
        puff,
        transforms,
        List.filled(
          transforms.length,
          const Rect.fromLTWH(0, 0, _puffSize, _puffSize),
        ),
        colors,
        BlendMode.modulate,
        null,
        Paint()..filterQuality = FilterQuality.low,
      );
    }
    final solid = Paint();
    for (final g in dust.grains) {
      if (g.kind == _Kind.puff) continue;
      final t = g.age / g.life;
      solid.color = g.color.withValues(alpha: (1 - t * t * t).clamp(0, 1));
      if (g.kind == _Kind.speck) {
        canvas.drawCircle(g.at, g.size, solid);
        continue;
      }
      canvas.save();
      canvas.translate(g.at.dx, g.at.dy);
      canvas.rotate(g.turn);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset.zero,
            width: g.size * 1.5,
            height: g.size,
          ),
          Radius.circular(g.size * .3),
        ),
        solid,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_DustPainter old) => old.dust != dust;
}
