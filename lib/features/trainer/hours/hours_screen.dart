import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import 'hours_bar.dart';
import 'hours_words.dart';

/// When a trainer works, and so when people can book them.
class HoursScreen extends ConsumerStatefulWidget {
  const HoursScreen({super.key});

  @override
  ConsumerState<HoursScreen> createState() => _HoursScreenState();
}

class _HoursScreenState extends ConsumerState<HoursScreen> {
  int? _start;
  int? _end;
  Set<int>? _days;

  static Set<int> _workdays(StaffProfile work) => {
    for (var d = 1; d <= 7; d++)
      if (!work.daysOff.contains(d)) d,
  };

  void _save(StaffProfile work) {
    final days = _days ?? _workdays(work);
    final ok = attempt(
      context,
      () => ref
          .read(gymProvider.notifier)
          .saveStaff(
            work.copyWith(
              startMinute: _start,
              endMinute: _end,
              daysOff: [
                for (var d = 1; d <= 7; d++)
                  if (!days.contains(d)) d,
              ],
            ),
          ),
      done: 'Your hours are saved',
    );
    if (!ok) return;
    setState(() => _start = _end = _days = null);
  }

  Future<void> _leave() async {
    final yes = await confirmSheet(
      context,
      title: 'Leave without saving?',
      body: 'Your new hours are not saved yet.',
      confirm: 'Leave',
      cancel: 'Keep editing',
    );
    if (!yes || !mounted) return;
    setState(() => _start = _end = _days = null);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && context.canPop()) context.pop();
    });
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(sessionProvider.select((s) => s.personId)) ?? '';
    final work = ref.watch(gymProvider.select((g) => g.staff[me]));
    if (work == null) return const _NoHours();
    ref.watch(gymProvider.select((g) => g.sessions));
    ref.watch(gymProvider.select((g) => g.appointments));

    final start = _start ?? work.startMinute;
    final end = _end ?? work.endMinute;
    final now = _workdays(work);
    final days = _days ?? now;
    final changed =
        start != work.startMinute ||
        end != work.endMinute ||
        days.length != now.length ||
        !days.containsAll(now);
    final booked = bookedAhead(ref.read(gymProvider), me, _today);
    final outside = booked.where((b) => isOutside(b, start, end, days)).length;
    return PopScope(
      canPop: !changed,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _leave();
      },
      child: KScreen(
        title: 'Your hours',
        hero: _Shift(
          start: start,
          end: end,
          days: days,
          booked: booked,
          onChanged: (a, b) => setState(() {
            _start = a;
            _end = b;
          }),
        ),
        bottom: KButton(
          'Save hours',
          expand: true,
          haptic: Haptic.medium,
          onPressed: changed ? () => _save(work) : null,
        ),
        children: [
          Section(
            title: 'Working days',
            child: _Week(
              days: days,
              onToggle: (d) => setState(
                () => _days = days.contains(d)
                    ? ({...days}..remove(d))
                    : {...days, d},
              ),
            ),
          ),
          _Meaning(text: bookingWords(start, end, days), outside: outside),
        ],
      ),
    );
  }

  /// Fixed while the screen is open, so blocks don't drop out as time passes.
  final DateTime _today = now();
}

/// The shift in big letters over the bar it is set on.
class _Shift extends StatelessWidget {
  const _Shift({
    required this.start,
    required this.end,
    required this.days,
    required this.booked,
    required this.onChanged,
  });

  final int start;
  final int end;
  final Set<int> days;
  final List<Booked> booked;
  final void Function(int start, int end) onChanged;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    Widget time(String word, int minute, {required bool right}) => Column(
      crossAxisAlignment: right
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        Text(word, style: KType.body.tint(k.onFloorMuted)),
        const V(2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: RollingNumber(
            minute,
            format: (m) => Fmt.minuteOfDay(m.round()),
            mass: Mass.kg5,
            rollIn: false,
            style: KType.hero.size(38).tint(k.onFloor),
          ),
        ),
      ],
    );
    return Padding(
      padding: KScreen.pagePadding(context).copyWith(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(child: time('From', start, right: false)),
              const H(Gap.md),
              Expanded(child: time('Until', end, right: true)),
            ],
          ),
          const V(Gap.md),
          HoursBar(
            start: start,
            end: end,
            days: days,
            booked: booked,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

/// Seven plates, Monday to Sunday. Coloured ones are on the bar.
class _Week extends StatelessWidget {
  const _Week({required this.days, required this.onToggle});

  final Set<int> days;
  final ValueChanged<int> onToggle;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return LayoutBuilder(
      builder: (context, box) {
        final size = ((box.maxWidth - 6 * 6) / 7).clamp(30.0, 52.0);
        final cell = box.maxWidth / 7;
        return Row(
          children: [
            for (var d = 1; d <= 7; d++)
              Pressable(
                onTap: () => onToggle(d),
                selected: days.contains(d),
                haptic: Haptic.medium,
                scale: .88,
                radius: size / 2,
                label: Fmt.weekday(DateTime(2024, 1, d)),
                child: SizedBox(
                  width: cell,
                  height: 54,
                  child: Center(
                    child: SpringBuilder(
                      to: days.contains(d) ? 1 : 0,
                      mass: Mass.kg5,
                      builder: (context, v, _) => Stack(
                        alignment: Alignment.center,
                        children: [
                          Container(
                            width: size,
                            height: size,
                            decoration: BoxDecoration(
                              color: k.sunken,
                              shape: BoxShape.circle,
                            ),
                          ),
                          Transform.scale(
                            scale: v.clamp(0, 1.2),
                            child: PlateDisc(
                              plate: k.plate,
                              size: size,
                              detail: PlateDetail.simple,
                              turn: v * .5,
                              child: const SizedBox.shrink(),
                            ),
                          ),
                          Text(
                            'MTWTFSS'[d - 1],
                            textScaler: TextScaler.noScaling,
                            style: KType.label
                                .size(15)
                                .tint(
                                  Color.lerp(
                                    k.muted,
                                    k.onAccent,
                                    v.clamp(0, 1),
                                  )!,
                                ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// What these hours do, in plain words.
class _Meaning extends StatelessWidget {
  const _Meaning({required this.text, required this.outside});

  final String text;

  /// Booked things that would fall outside.
  final int outside;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(text, style: KType.body.tint(k.ink)),
        AnimatedSize(
          duration: Motion.base,
          alignment: Alignment.topCenter,
          child: outside == 0
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: Gap.md),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Icon(Ph.warningFill, size: 17, color: k.warn),
                      ),
                      const H(8),
                      Expanded(
                        child: Text(
                          outside == 1
                              ? 'One thing you agreed to this week lies outside. It stays as it is.'
                              : '$outside things you agreed to this week lie outside. They stay as they are.',
                          style: KType.caption.size(14).tint(k.warn),
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

class _NoHours extends StatelessWidget {
  const _NoHours();

  @override
  Widget build(BuildContext context) => const KScreen(
    title: 'Your hours',
    children: [
      EmptyState(
        title: 'No working hours',
        body: 'Only people on the team have hours. Ask the owner to add yours.',
      ),
    ],
  );
}
