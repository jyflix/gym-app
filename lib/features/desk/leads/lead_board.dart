import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../lead/call_sheet.dart';
import '../lead/lead_moves.dart';
import '../lead/plan_visit_sheet.dart';
import 'board_layout.dart';
import 'board_parts.dart';
import 'card_lift.dart';
import 'folding_column.dart';
import 'lead_card.dart';
import 'lead_words.dart';

/// Everyone who might join, in columns by stage. Swipe the board to look at
/// another stage. Pick a card up and carry or throw it to the next one.
class LeadBoard extends ConsumerStatefulWidget {
  const LeadBoard({super.key, required this.page, required this.onAdd});

  /// The stage in view. Between two stages while the board moves. Unbounded,
  /// and owned by the screen, because the rail follows it too.
  final AnimationController page;
  final VoidCallback onAdd;

  @override
  ConsumerState<LeadBoard> createState() => _LeadBoardState();
}

class _LeadBoardState extends ConsumerState<LeadBoard>
    with TickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);

  /// Dips when a card lands.
  late final AnimationController _thud = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );

  /// Moves the first card a little, once, to show that cards can be moved.
  late final AnimationController _nudge = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );
  Timer? _hint;
  static bool _hinted = false;

  Duration _last = Duration.zero;
  late BoardGeometry _geometry;

  CardLift? _lift;
  OverlayEntry? _overlay;
  final _home = GlobalKey();
  final _goal = GlobalKey();
  final _door = GlobalKey();

  /// Column the board stands at while a card is carried over it.
  double _base = 0;
  double _atEdge = 0;

  /// Column that took the last card.
  int? _hit;

  /// The place after the last stage: signing up.
  static final _signUp = openStages.length;

  AnimationController get _page => widget.page;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final width = MediaQuery.sizeOf(context).width;
    _geometry = BoardGeometry(
      width: width,
      gutter: width >= 700 ? Gap.xl : Gap.page,
      columns: openStages.length,
    );
    final awake = TickerMode.valuesOf(context).enabled;
    if (awake && !_hinted && _hint == null && !Motion.reduced(context)) {
      _hint = Timer(const Duration(milliseconds: 1500), () {
        if (!mounted || _lift != null || _page.value != 0) return;
        _hinted = true;
        _nudge.springTo(0, mass: Mass.kg15, velocity: 440);
      });
    }
    // Another tab was opened while a card was in the air.
    if (!awake && _lift != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _putBack();
      });
    }
  }

  @override
  void dispose() {
    _overlay?.remove();
    _overlay = null;
    _lift?.dispose();
    _hint?.cancel();
    _ticker.dispose();
    _nudge.dispose();
    _thud.dispose();
    super.dispose();
  }

  // Swiping the board ---------------------------------------------------------

  void _swipe(DragUpdateDetails d) {
    final out = _page.value < 0 || _page.value > _geometry.last;
    _page.value -= d.delta.dx / _geometry.stride * (out ? .35 : 1);
  }

  void _swiped(DragEndDetails d) {
    final v = -d.velocity.pixelsPerSecond.dx / _geometry.stride;
    final at = _page.value;
    final to = v.abs() > .9
        ? (v > 0 ? at.floor() + 1 : at.ceil() - 1)
        : at.round();
    _show(to, velocity: v);
  }

  void _show(num stage, {double? velocity}) {
    final to = stage.clamp(0, _geometry.last).toDouble();
    Motion.reduced(context)
        ? _page.value = to
        : _page.springTo(to, mass: Mass.kg15, velocity: velocity);
  }

  // Carrying a card -----------------------------------------------------------

  void _pickUp(Lead lead, int column, BuildContext slot, Offset finger) {
    final box = slot.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    if (_lift != null) _putBack();
    _hinted = true;
    Haptics.fire(Haptic.medium);
    final lift = CardLift(
      lead: lead,
      from: column,
      size: box.size,
      grip: finger - box.localToGlobal(Offset.zero),
      finger: finger,
    );
    _base = _page.value.roundToDouble().clamp(0, _geometry.last);
    _atEdge = 0;
    _raise(lift);
  }

  void _raise(CardLift lift) {
    final overlay = OverlayEntry(builder: (_) => LiftedCard(lift));
    _overlay = overlay;
    Overlay.of(context).insert(overlay);
    _last = Duration.zero;
    if (!_ticker.isActive) _ticker.start();
    setState(() => _lift = lift);
  }

  void _carry(Offset finger) {
    final lift = _lift;
    if (lift == null || lift.phase != LiftPhase.held) return;
    lift.finger = finger;
  }

  /// Lets go. A quick flick sends the card on, otherwise it drops where it is.
  void _letGo(Offset speed) {
    final lift = _lift;
    if (lift == null || lift.phase != LiftPhase.held) return;
    final over = lift.to - lift.from;
    final way = speed.dx.sign.toInt();
    final to = switch (speed.dx.abs() > 620) {
      false => lift.to,
      true when over == 0 => lift.from + way,
      true => over.sign == way ? lift.to : lift.from,
    };
    _send(lift, to, speed);
  }

  void _send(CardLift lift, int to, Offset speed) {
    final goal = to.clamp(0, _signUp);
    lift.release(speed);
    setState(() => lift.to = goal);
    _show(goal);
    if (Motion.reduced(context)) _land(lift);
  }

  void _tick(Duration elapsed) {
    final lift = _lift;
    if (lift == null || lift.phase == LiftPhase.parked) return _ticker.stop();
    final dt = _last == Duration.zero
        ? 1 / 60
        : ((elapsed - _last).inMicroseconds / 1e6).clamp(0.0, .04);
    _last = elapsed;
    // Someone else moved or removed them in the meantime.
    final known = ref.read(gymProvider).lead(lift.lead.id);
    if (known == null || known.stage != lift.lead.stage) return _putBack();
    final landed = lift.step(dt, _placeOf(lift));
    if (lift.phase == LiftPhase.held) _hover(lift, dt);
    if (landed) _land(lift);
  }

  /// Where the card will lie, on the screen.
  Offset? _placeOf(CardLift lift) {
    final key = lift.to == lift.from
        ? _home
        : lift.to == _signUp
        ? _door
        : _goal;
    final box = key.currentContext?.findRenderObject();
    return box is RenderBox && box.hasSize
        ? box.localToGlobal(Offset.zero)
        : null;
  }

  /// Slides the board along under a carried card and finds the stage below it.
  void _hover(CardLift lift, double dt) {
    final g = _geometry;
    final x = lift.middle.dx;
    if (g.inView == 1) {
      // Held against the edge of the screen, the board moves on.
      final edge = lift.finger.dx > g.width - 36
          ? 1
          : lift.finger.dx < 36
          ? -1
          : 0;
      _atEdge = edge == 0 ? 0 : _atEdge + dt;
      final next = _base + edge;
      if (_atEdge > .55 && next >= 0 && next <= g.last) {
        _atEdge = 0;
        _base = next;
        Haptics.fire(Haptic.select);
      }
    }
    // The further it is pulled out, the more of the next stage comes into view.
    final first = g.leftOf(_base.round(), _base);
    final last = first + g.inView * g.stride - BoardGeometry.gap;
    final off = x > last - g.column / 2
        ? x - last + g.column / 2
        : math.min(0.0, x - first - g.column / 2);
    var pull = off.sign * math.min(.46, off.abs() / g.stride * .95);
    if (_base == 0 && pull < 0) pull *= .15;
    _page.value += (_base + pull - _page.value) * (1 - math.exp(-dt * 15));

    final over = g.columnAt(x, _page.value).clamp(0, _signUp);
    if (over == lift.to) return;
    Haptics.fire(Haptic.select);
    setState(() => lift.to = over);
  }

  /// The card touches the board.
  void _land(CardLift lift) {
    if (_lift != lift) return;
    Haptics.fire(Haptic.heavy);
    _hit = lift.to;
    if (!Motion.reduced(context)) {
      _thud.animateWith(
        SpringSimulation(Mass.kg5.spring, _thud.value, 0, 190, snapToEnd: true),
      );
    }
    final lead = lift.lead;
    if (lift.to == lift.from) return _clear();
    if (lift.to == _signUp) {
      _goThroughDoor(lift);
      return;
    }
    final stage = openStages[lift.to];
    if (stage == LeadStage.trial) {
      _askWhen(lift);
      return;
    }
    _clear();
    moveTo(context, ref, lead, stage);
  }

  /// A trial needs a day, so the card waits in its new place until there is one.
  Future<void> _askWhen(CardLift lift) async {
    _overlay?.remove();
    _overlay = null;
    setState(() => lift.phase = LiftPhase.parked);
    final planned = await planFirstVisit(context, ref, lift.lead);
    if (!mounted || _lift != lift) return;
    if (planned) return _clear();
    final place = _placeOf(lift);
    if (place == null || Motion.reduced(context)) return _putBack();
    // Nothing planned: back to where it was.
    lift.at = place;
    _raise(lift);
    _send(lift, lift.from, Offset.zero);
  }

  /// Opens the sign-up form. The card stays at the door until the form covers
  /// it, then it is back in its place.
  Future<void> _goThroughDoor(CardLift lift) async {
    setState(() => lift.phase = LiftPhase.parked);
    await context.push('/desk/join?lead=${lift.lead.id}');
    if (mounted && _lift == lift) _putBack();
  }

  /// Ends the move. The board shows what the club knows.
  void _clear() {
    _overlay?.remove();
    _overlay = null;
    final lift = _lift;
    setState(() => _lift = null);
    _ticker.stop();
    // The overlay may still draw it in this frame.
    WidgetsBinding.instance.addPostFrameCallback((_) => lift?.dispose());
  }

  void _putBack() {
    final lift = _lift;
    if (lift == null) return;
    _show(lift.from);
    _clear();
  }

  // The columns ---------------------------------------------------------------

  Future<void> _call(Lead lead) => callLead(context, ref, lead);

  /// A card that can be picked up. While it is [away] only its place is left,
  /// but the finger that took it still belongs here.
  Widget _card(Lead lead, int column, {required bool first, Size? away}) =>
      Builder(
        builder: (slot) => Semantics(
          customSemanticsActions: {
            if (column + 1 < openStages.length)
              CustomSemanticsAction(
                label: 'Move to ${openStages[column + 1].label}',
              ): () =>
                  _moveQuietly(lead, column + 1),
          },
          child: GestureDetector(
            onHorizontalDragStart: (d) =>
                _pickUp(lead, column, slot, d.globalPosition),
            onHorizontalDragUpdate: (d) => _carry(d.globalPosition),
            onHorizontalDragEnd: (d) => _letGo(d.velocity.pixelsPerSecond),
            onLongPressStart: (d) =>
                _pickUp(lead, column, slot, d.globalPosition),
            onLongPressMoveUpdate: (d) => _carry(d.globalPosition),
            onLongPressEnd: (d) => _letGo(d.velocity.pixelsPerSecond),
            child: AnimatedBuilder(
              animation: _nudge,
              builder: (context, child) {
                final x = first ? _nudge.value : 0.0;
                return Transform(
                  alignment: Alignment.bottomCenter,
                  transform: Matrix4.translationValues(x, 0, 0)
                    ..rotateZ(x / 1500),
                  child: child,
                );
              },
              child: away != null
                  ? CardSlot(key: _home, size: away)
                  : LeadCard(
                      lead: lead,
                      onTap: () => context.push('/desk/lead/${lead.id}'),
                      onCall: () => _call(lead),
                    ),
            ),
          ),
        ),
      );

  /// The same move for people who can't drag.
  Future<void> _moveQuietly(Lead lead, int column) async {
    final stage = openStages[column];
    if (stage == LeadStage.trial) {
      await planFirstVisit(context, ref, lead);
    } else {
      moveTo(context, ref, lead, stage);
    }
  }

  Widget _column(GymState gym, int index) {
    final lift = _lift;
    final guest = lift != null && lift.to == index && lift.from != index
        ? lift
        : null;
    final leads = [
      for (final l in leadsAt(gym, openStages[index]))
        if (l.id != guest?.lead.id) l,
    ];
    final column = FoldingColumn(
      children: [
        // A card that comes in lies on top until the club has sorted it.
        if (guest != null)
          KeyedSubtree(
            key: ValueKey(guest.lead.id),
            child: CardSlot(
              key: _goal,
              size: guest.size,
              wanted: true,
              child: guest.phase == LiftPhase.parked
                  ? LeadCard(lead: guest.lead)
                  : null,
            ),
          ),
        for (final (i, l) in leads.indexed)
          KeyedSubtree(
            key: ValueKey(l.id),
            child: _card(
              l,
              index,
              first: i == 0 && index == 0,
              away: l.id == lift?.lead.id ? lift?.size : null,
            ),
          ),
        if (leads.isEmpty && guest == null)
          NobodyHere(
            key: const ValueKey('nobody'),
            stage: openStages[index],
            onAdd: widget.onAdd,
          ),
      ],
    );
    return AnimatedBuilder(
      animation: _thud,
      builder: (context, child) => Transform.translate(
        offset: Offset(0, _hit == index ? _thud.value : 0),
        child: child,
      ),
      child: column,
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(gymProvider.select((g) => g.leads));
    final gym = ref.read(gymProvider);
    final lift = _lift;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragStart: (_) => _page.stop(),
      onHorizontalDragUpdate: _swipe,
      onHorizontalDragEnd: _swiped,
      child: BoardLayout(
        page: _page,
        geometry: _geometry,
        minHeight: 300,
        children: [
          for (var i = 0; i < openStages.length; i++) _column(gym, i),
          SignUpDoor(key: _door, open: lift != null && lift.to == _signUp),
        ],
      ),
    );
  }
}
