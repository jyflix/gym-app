import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';
import '../gate/name_search.dart';
import '../member/door.dart';
import '../member/plan_words.dart';
import 'fix.dart';
import 'gate_ring.dart';
import 'pass_eye.dart';
import 'scan_foot.dart';
import 'verdict.dart';
import 'verdict_card.dart';

/// The gate at the front desk. Hold a pass in the frame, and the frame closes
/// around the person: green and in, or the reason why not and the button that
/// fixes it. Then it opens for the next one by itself.
class ScanScreen extends ConsumerStatefulWidget {
  const ScanScreen({super.key});

  @override
  ConsumerState<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends ConsumerState<ScanScreen>
    with TickerProviderStateMixin {
  late final PassEye _eye = PassEye(onCode: _see);

  /// The corners of the frame, open (0) or closed around someone (1).
  late final AnimationController _close = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );

  /// The card, below the screen (0) or up (1).
  late final AnimationController _rise = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );

  /// How long the card stays when nobody has to do anything.
  late final AnimationController _stay = AnimationController(vsync: this)
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) _next();
    });
  late final Listenable _moves = Listenable.merge([_close, _rise, _stay]);

  Verdict? _verdict;
  Timer? _wait;

  /// Whose pass is still in front of the camera.
  String? _before;
  Timer? _forget;
  String? _hint;
  Timer? _hush;
  double _cardHeight = 320;
  double _footHeight = 180;

  @override
  void initState() {
    super.initState();
    unawaited(_eye.open());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // No camera and no light behind someone's file. Tickers stop there too.
    _eye.look(on: TickerMode.valuesOf(context).enabled);
  }

  @override
  void dispose() {
    _wait?.cancel();
    _forget?.cancel();
    _hush?.cancel();
    _eye.dispose();
    _close.dispose();
    _rise.dispose();
    _stay.dispose();
    super.dispose();
  }

  // What happens -------------------------------------------------------------

  /// The camera sees a code, several times a second while it is in view.
  void _see(String code) {
    if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? true)) return;
    final id = readPass(code)?.personId;
    final again = id != null && id == _before;
    _before = id;
    _forget?.cancel();
    _forget = Timer(const Duration(seconds: 3), () => _before = null);
    if (!again) _read(code);
  }

  void _read(String code) {
    final verdict = judgeCode(ref.read(gymProvider), code, now());
    verdict.ruling == Ruling.notAPass ? _say(verdict.reason) : _answer(verdict);
  }

  void _say(String hint) {
    setState(() => _hint = hint);
    _hush?.cancel();
    _hush = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _hint = null);
    });
  }

  /// Someone found by name goes through the same gate.
  Future<void> _find() async {
    final who = await pickVisitor(context, ref);
    if (who == null || !mounted) return;
    _answer(judge(ref.read(gymProvider), who, now()));
  }

  /// Opens the gate when it can be opened, and shows the answer.
  void _answer(Verdict verdict) {
    final who = verdict.person;
    if (verdict.opens && who != null) {
      final gym = ref.read(gymProvider);
      final store = ref.read(gymProvider.notifier);
      if (!attempt(context, () => store.open(gym, who))) return;
    }
    _show(verdict);
  }

  void _show(Verdict verdict) {
    _wait?.cancel();
    _stay.reset();
    // The card before may still be on its way out, and would take this one along.
    _rise.stop();
    setState(() {
      _verdict = verdict;
      _hint = null;
    });
    Haptics.fire(verdict.opens ? Haptic.medium : Haptic.heavy);
    if (Motion.reduced(context)) {
      _close.value = 1;
      _rise.value = 1;
    } else {
      _close.springTo(1, mass: Mass.kg5);
      _wait = Timer(const Duration(milliseconds: 170), () {
        _rise.springTo(1, mass: Mass.kg15);
        if (!verdict.opens) return;
        // Chalk flies when the portrait lands on the card.
        _wait = Timer(const Duration(milliseconds: 250), _clap);
      });
    }
    if (!verdict.opens) return;
    // A bill or a plan that ends soon takes a moment longer to read.
    final gym = ref.read(gymProvider);
    final who = verdict.person;
    final more =
        who != null &&
        (gym.owedBy(who.id) > 0 || planWords(gym, who).tone == Tone.warn);
    _stay
      ..duration = Duration(milliseconds: more ? 7000 : 3200)
      ..forward();
  }

  void _clap() {
    final box = mounted ? context.findRenderObject() : null;
    if (box is! RenderBox) return;
    ChalkLayer.maybeOf(context)
        ?.clap(box.localToGlobal(_faceIn(box.size).center), power: .8);
  }

  /// Makes room for the next one.
  Future<void> _next() async {
    _wait?.cancel();
    _stay.stop();
    if (_verdict == null) return;
    if (Motion.reduced(context)) {
      _close.value = 0;
      _rise.value = 0;
    } else {
      _close.springTo(0, mass: Mass.kg15);
      await _rise.animateTo(0, duration: Motion.base, curve: Motion.exit);
    }
    if (mounted && _rise.value <= .01) setState(() => _verdict = null);
  }

  void _fixed(Fixed result) {
    final who = _verdict?.person;
    switch (result) {
      case Fixed.letIn when who != null:
        final gym = ref.read(gymProvider);
        _show(Verdict(Ruling.welcome, person: gym.person(who.id)));
      case Fixed.letOut:
        _next();
      case Fixed.done when who != null:
        // Something else may be in the way now, so ask again.
        final gym = ref.read(gymProvider);
        final verdict = judge(gym, gym.person(who.id), now());
        verdict.opens ? _next() : _show(verdict);
      default:
        break;
    }
  }

  void _openFile() {
    final who = _verdict?.person;
    if (who == null) return;
    _next();
    context.push('/desk/member/${who.id}');
  }

  // How it looks -------------------------------------------------------------

  static const _face = 148.0;

  Rect _frameIn(Size size) {
    final media = MediaQuery.of(context);
    final top = media.padding.top + 72;
    final bottom = size.height - _footHeight - 22;
    final side = math.min(
      math.min(size.width * .7, 300.0),
      math.max(110.0, (bottom - top) * .9),
    );
    return Rect.fromCenter(
      center: Offset(size.width / 2, (top + bottom) / 2),
      width: side,
      height: side,
    );
  }

  Rect _faceIn(Size size) => Rect.fromCenter(
    center: Offset(
      size.width / 2,
      math.max(
        MediaQuery.paddingOf(context).top + _face / 2 + 12,
        size.height - _cardHeight - _cardGap,
      ),
    ),
    width: _face,
    height: _face,
  );

  double get _cardGap => math.max(MediaQuery.paddingOf(context).bottom, 12);

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: k.floor,
        resizeToAvoidBottomInset: false,
        body: Needs(
          Permission.checkIn,
          child: LayoutBuilder(
            builder: (context, box) => ListenableBuilder(
              listenable: _eye,
              builder: (context, _) => _scene(context, box.biggest),
            ),
          ),
        ),
      ),
    );
  }

  Widget _scene(BuildContext context, Size size) {
    final k = context.k;
    final verdict = _verdict;
    final frame = _frameIn(size);
    final face = _faceIn(size);
    final gutter = KScreen.pagePadding(context);
    final blind = _eye.state.blind;
    return Stack(
      fit: StackFit.expand,
      children: [
        RubberFloor(
          seed: 8,
          child: SizedBox.expand(child: _eye.hasPicture ? EyeView(_eye) : null),
        ),
        AnimatedBuilder(
          animation: _moves,
          builder: (context, _) => CustomPaint(
            painter: GateScrim(
              hole: GateRing.outlineOf(frame, face, _close.value, _rise.value),
              dim: _eye.hasPicture
                  ? .5 + .25 * _rise.value.clamp(0, 1)
                  : .4 * _rise.value.clamp(0, 1),
            ),
          ),
        ),
        if (blind)
          Positioned.fromRect(
            rect: frame,
            child: AnimatedBuilder(
              animation: _close,
              builder: (context, child) => Opacity(
                opacity: (1 - _close.value * 2).clamp(0, 1),
                child: child,
              ),
              child: Icon(
                Ph.cameraSlash,
                size: frame.width * .26,
                color: k.onFloorMuted,
              ),
            ),
          ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: MeasureSize(
            onChange: (s) => setState(() => _footHeight = s.height),
            child: IgnorePointer(
              ignoring: verdict != null,
              child: AnimatedBuilder(
                animation: _rise,
                builder: (context, child) => Opacity(
                  opacity: (1 - _rise.value * 1.6).clamp(0, 1),
                  child: child,
                ),
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: gutter.copyWith(bottom: 14),
                    child: ScanFoot(
                      eye: _eye.state,
                      hint: _hint,
                      onTry: (who) => _read(codeFor(who.id, now())),
                      onFind: _find,
                      onAskAgain: () => unawaited(_eye.open()),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (verdict != null) ..._answerOf(context, verdict, size, face),
        IgnorePointer(
          child: AnimatedBuilder(
            animation: _moves,
            builder: (context, _) => CustomPaint(
              painter: GateRing(
                frame: frame,
                face: face,
                closed: _close.value,
                moved: _rise.value,
                left: 1 - _stay.value,
                color: _colorOf(verdict?.tone),
                searching: blind ? k.onFloorMuted : k.onFloor,
              ),
            ),
          ),
        ),
        if (verdict?.person case final who?)
          _Portrait(
            moves: _moves,
            at: () => GateRing.rectOf(frame, face, _close.value, _rise.value),
            grown: _close,
            child: LivingAvatar(
              look: who.look,
              size: _face - 18,
              label: who.name,
              onTap: ref.watch(canProvider(Permission.viewMembers))
                  ? _openFile
                  : null,
            ),
          ),
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: gutter.copyWith(top: 6),
              child: _Bar(eye: _eye),
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _answerOf(
    BuildContext context,
    Verdict verdict,
    Size size,
    Rect face,
  ) {
    final k = context.k;
    final who = verdict.person;
    final width = math.min(size.width - 24, 480.0);
    final top = MediaQuery.paddingOf(context).top + 62;
    return [
      // A tap next to the card makes room for the next one.
      Positioned.fill(
        child: Semantics(
          button: true,
          label: 'Next person',
          onTap: _next,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _next,
          ),
        ),
      ),
      Positioned(
        left: (size.width - width) / 2,
        width: width,
        bottom: _cardGap,
        child: AnimatedBuilder(
          animation: _rise,
          builder: (context, child) => Transform.translate(
            offset: Offset(0, (1 - _rise.value) * (_cardHeight + _cardGap)),
            child: child,
          ),
          child: GestureDetector(
            onVerticalDragEnd: (d) {
              if ((d.primaryVelocity ?? 0) > 240) _next();
            },
            child: MeasureSize(
              onChange: (s) => setState(() => _cardHeight = s.height),
              child: Material(
                color: k.surface,
                borderRadius: BorderRadius.circular(Corner.sheet),
                child: VerdictCard(
                  key: ValueKey((who?.id, verdict.ruling)),
                  verdict: verdict,
                  onFixed: _fixed,
                  onBusy: () => _stay
                    ..stop()
                    ..value = 0,
                  onFile: _openFile,
                ),
              ),
            ),
          ),
        ),
      ),
      Positioned(
        left: 24,
        right: 24,
        top: top,
        bottom: math.max(0, size.height - face.top + 12),
        child: IgnorePointer(
          child: AnimatedBuilder(
            animation: _rise,
            builder: (context, child) =>
                Opacity(opacity: _rise.value.clamp(0, 1), child: child),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: FlexText(
                verdict.ruling.word,
                key: ValueKey(verdict),
                style: KType.display.size(50).tint(_colorOf(verdict.tone)),
                delay: const Duration(milliseconds: 190),
              ),
            ),
          ),
        ),
      ),
    ];
  }

  static Color _colorOf(Tone? tone) => switch (tone) {
    Tone.good => Plate.green.inkOnDark,
    Tone.warn => Plate.yellow.fill,
    _ => Plate.red.inkOnDark,
  };
}

/// The person the frame has closed around. Travels with it.
class _Portrait extends StatelessWidget {
  const _Portrait({
    required this.moves,
    required this.at,
    required this.grown,
    required this.child,
  });

  final Listenable moves;
  final Rect Function() at;
  final Animation<double> grown;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: moves,
    builder: (context, child) {
      final v = grown.value.clamp(0.0, 1.2);
      return Positioned.fromRect(
        rect: Rect.fromCircle(
          center: at().center,
          radius: _ScanScreenState._face / 2 - 9,
        ),
        child: Transform.scale(
          scale: v,
          child: Opacity(opacity: v.clamp(0, 1), child: child),
        ),
      );
    },
    child: child,
  );
}

class _Bar extends StatelessWidget {
  const _Bar({required this.eye});

  final PassEye eye;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Row(
      children: [
        KIconButton(
          Ph.x,
          label: 'Close',
          color: k.onFloor,
          background: k.floorRaised,
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/desk/gate'),
        ),
        const Spacer(),
        if (eye.hasTorch)
          KIconButton(
            eye.torchOn ? Ph.flashlightFill : Ph.flashlight,
            label: eye.torchOn ? 'Turn the light off' : 'Turn the light on',
            color: eye.torchOn ? k.floor : k.onFloor,
            background: eye.torchOn ? k.onFloor : k.floorRaised,
            onPressed: eye.toggleTorch,
          ),
        if (eye.hasTwoSides) ...[
          const H(Gap.sm),
          KIconButton(
            Ph.cameraRotate,
            label: 'Use the other camera',
            color: k.onFloor,
            background: k.floorRaised,
            onPressed: eye.turnAround,
          ),
        ],
      ],
    );
  }
}
