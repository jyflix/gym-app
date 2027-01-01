import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';
import '../receipt/file_route.dart';
import 'locker_kind.dart';

/// What someone wants to do with the locker they are looking into.
enum LockerMove { give, empty, breaks, works, tell, file }

/// What is in locker [number] and what you can do with it. It follows the store,
/// so it is right even when someone leaves while it is open.
Future<LockerMove?> showLocker(BuildContext context, int number) =>
    showKSheet<LockerMove>(
      context,
      title: 'Locker $number',
      builder: (_) => _LockerSheet(number),
    );

class _LockerSheet extends ConsumerWidget {
  const _LockerSheet(this.number);

  final int number;

  String _brokenWords(Ticket? job) => switch (job?.status) {
    null => 'Nobody gets this one until it works again.',
    TicketStatus.open => 'The technician has the job, but has not started yet.',
    TicketStatus.doing => 'The technician is working on it.',
    TicketStatus.waiting => 'The technician is waiting for parts.',
    TicketStatus.done =>
      'The technician says it is fixed. Try the door before you hand it out.',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final locker = ref.watch(
      gymProvider.select(
        (g) => g.lockers.where((l) => l.number == number).firstOrNull,
      ),
    );
    final who = ref.watch(
      gymProvider.select((g) => g.personOrNull(locker?.memberId)),
    );
    final job = ref.watch(gymProvider.select((g) => lockerJob(g, number)));
    final reports = ref.watch(canProvider(Permission.reportIssues));
    final file = who == null || !ref.watch(canProvider(Permission.viewMembers))
        ? null
        : fileRoute(ref.read(gymProvider), who);
    if (locker == null) {
      return Text('This locker is gone.', style: KType.body.tint(k.muted));
    }
    final kind = LockerKind.of(locker);
    final since = locker.since;

    Widget words(String text) => Text(text, style: KType.body.tint(k.muted));
    Widget act(String label, LockerMove move, {bool main = false}) => KButton(
      label,
      kind: main ? KButtonKind.filled : KButtonKind.tonal,
      expand: true,
      haptic: main ? Haptic.medium : Haptic.light,
      onPressed: () => Navigator.pop(context, move),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: switch (kind) {
        LockerKind.free => [
          words(
            'It is free. Whoever gets it opens it with their pass until they leave.',
          ),
          const V(Gap.xl),
          act('Give it to someone', LockerMove.give, main: true),
          const V(Gap.sm),
          act('It is broken', LockerMove.breaks),
        ],
        LockerKind.used => [
          KGroup(
            children: [
              KRow(
                title: who?.name ?? 'Someone without an account',
                subtitle: since == null
                    ? null
                    : 'Since ${Fmt.time(since)}${sameDay(since, now()) ? '' : ', ${Fmt.day(since)}'}',
                leading: who == null
                    ? const IconWell(Ph.userFill)
                    : PersonAvatar(look: who.look),
                onTap: file == null
                    ? null
                    : () => Navigator.pop(context, LockerMove.file),
              ),
            ],
          ),
          const V(Gap.lg),
          words(
            'Look inside before you take it back. The next person can have it right away.',
          ),
          const V(Gap.xl),
          act('It is empty, take it back', LockerMove.empty, main: true),
          const V(Gap.sm),
          act('It is broken', LockerMove.breaks),
        ],
        LockerKind.broken => [
          words(_brokenWords(job)),
          const V(Gap.xl),
          act('It works again', LockerMove.works, main: true),
          if (reports && (job == null || !job.isOpen)) ...[
            const V(Gap.sm),
            act('Tell the technician', LockerMove.tell),
          ],
        ],
      },
    );
  }
}
