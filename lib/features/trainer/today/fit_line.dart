import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import 'duty.dart';

/// Whether a requested time works for the trainer, in words.
class FitLine extends ConsumerWidget {
  const FitLine({
    super.key,
    required this.gone,
    required this.clash,
    this.onFloor = false,
  });

  /// The time has already passed.
  final bool gone;

  /// What the trainer does at that time, or null when they are free.
  final Duty? clash;
  final bool onFloor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final gym = ref.read(gymProvider);
    final (icon, text, good) = switch (clash) {
      _ when gone => (
        Ph.clockCountdown,
        'This time has passed. Decline it and agree on a new one.',
        false,
      ),
      null => (Ph.check, 'You are free then', true),
      ClassDuty(:final session) => (
        Ph.warningFill,
        'You teach ${gym.classType(session.typeId).name} at ${Fmt.time(session.start)}',
        false,
      ),
      MeetingDuty(:final appointment) => (
        Ph.warningFill,
        '${gym.person(appointment.memberId).firstName} is booked at ${Fmt.time(appointment.start)}',
        false,
      ),
    };
    final color = onFloor
        ? (good ? Plate.green : Plate.yellow).inkOnDark
        : (good ? Tone.good : Tone.warn).ink(k);
    return Row(
      children: [
        Icon(icon, size: 16, color: color),
        const H(6),
        Expanded(
          child: Text(text, style: KType.caption.weight(560).tint(color)),
        ),
      ],
    );
  }
}
