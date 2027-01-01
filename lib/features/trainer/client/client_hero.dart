import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';
import '../clients/client_board.dart';
import '../clients/client_row.dart';
import 'plan_session_sheet.dart';

/// One person on the gym floor: their face, whether they are here, and what to
/// look out for.
class ClientHero extends ConsumerWidget {
  const ClientHero({super.key, required this.who});

  final Person who;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final id = who.id;
    final inside = ref.watch(gymProvider.select((g) => g.isInside(id)));
    final last = ref.watch(gymProvider.select((g) => g.lastVisit(id)));
    final visits = ref.watch(
      gymProvider.select((g) => g.weekdaysVisited(id, now()).length),
    );
    final profile = ref.watch(gymProvider.select((g) => g.profileOf(id)));
    return Padding(
      padding: KScreen.pagePadding(context).copyWith(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Hero(
                tag: ClientFace.tagOf(id),
                // A plain portrait while it grows, the living one on arrival.
                flightShuttleBuilder: (_, _, _, _, _) =>
                    FittedBox(child: PersonAvatar(look: who.look, size: 116)),
                child: LivingAvatar(look: who.look, size: 116, label: who.name),
              ),
              const H(18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Presence(last: last, inside: inside),
                    const V(11),
                    WeekDots(
                      visits: visits,
                      goal: profile.weeklyGoal,
                      onFloor: true,
                      size: 13,
                    ),
                    const V(6),
                    Text(
                      '$visits of ${Fmt.count(profile.weeklyGoal, 'visit')} this week',
                      style: KType.caption.size(14).tint(k.onFloorMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const V(Gap.lg),
          _Notes(who: who, notes: profile.notes),
          const V(Gap.lg),
          KButton(
            'Plan a session',
            icon: Ph.calendarPlus,
            kind: KButtonKind.floor,
            expand: true,
            onPressed: () => planSession(context, ref, client: who),
          ),
        ],
      ),
    );
  }
}

/// Here now, or when they last were.
class _Presence extends StatelessWidget {
  const _Presence({required this.last, required this.inside});

  final DateTime? last;
  final bool inside;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Row(
      children: [
        if (inside) ...[
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Plate.green.inkOnDark,
            ),
          ),
          const H(8),
        ],
        Expanded(
          child: Text(
            seenText(last: last, inside: inside),
            style: KType.heading.size(18).tint(k.onFloor),
          ),
        ),
      ],
    );
  }
}

/// Injuries and habits, always in sight. Tap to change them.
class _Notes extends ConsumerWidget {
  const _Notes({required this.who, required this.notes});

  final Person who;
  final String notes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final edits = ref.watch(canProvider(Permission.viewProgress));
    final empty = notes.isEmpty;
    if (empty && !edits) return const SizedBox.shrink();
    final body = Container(
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
      decoration: BoxDecoration(
        color: k.floorRaised,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(Ph.bandaidsFill, size: 20, color: k.floorAccent),
          ),
          const H(11),
          Expanded(
            child: AnimatedSize(
              duration: Motion.base,
              alignment: Alignment.topLeft,
              child: Text(
                empty ? 'Add injuries and things to watch' : notes,
                style: KType.body.tint(empty ? k.onFloorMuted : k.onFloor),
              ),
            ),
          ),
          if (edits) ...[
            const H(Gap.md),
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(
                empty ? Ph.plus : Ph.pencilSimple,
                size: 17,
                color: k.onFloorMuted,
              ),
            ),
          ],
        ],
      ),
    );
    if (!edits) return body;
    return Pressable(
      onTap: () => editNotes(context, who, notes),
      scale: .98,
      radius: 16,
      hint: 'Edit the notes',
      child: body,
    );
  }
}

/// Opens the notes of [who] for editing.
Future<void> editNotes(BuildContext context, Person who, String notes) =>
    showKSheet<void>(
      context,
      title: 'Notes on ${who.firstName}',
      subtitle: 'Injuries, fears, what works. Only staff can read this.',
      builder: (_) => _NotesForm(who: who, notes: notes),
    );

class _NotesForm extends ConsumerStatefulWidget {
  const _NotesForm({required this.who, required this.notes});

  final Person who;
  final String notes;

  @override
  ConsumerState<_NotesForm> createState() => _NotesFormState();
}

class _NotesFormState extends ConsumerState<_NotesForm> {
  late final _text = TextEditingController(text: widget.notes);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _save() {
    final ok = attempt(
      context,
      () => ref
          .read(gymProvider.notifier)
          .saveClientNotes(widget.who.id, _text.text),
      done: 'Notes saved',
    );
    if (ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      KField(
        label: 'Notes',
        controller: _text,
        autofocus: true,
        maxLines: 5,
        maxLength: 300,
        hint: 'Left knee clicks on deep squats.',
        capitalization: TextCapitalization.sentences,
      ),
      const V(Gap.lg),
      KButton('Save notes', expand: true, onPressed: _save),
    ],
  );
}

/// Starts a phone call, or shows the number when this device can't call.
Future<void> callPerson(BuildContext context, Person who) async {
  final number = who.phone.replaceAll(RegExp('[^0-9+]'), '');
  var calling = false;
  try {
    calling = await launchUrl(Uri(scheme: 'tel', path: number));
  } on PlatformException {
    calling = false;
  } on MissingPluginException {
    calling = false;
  }
  if (calling || !context.mounted) return;
  KToast.show(
    context,
    '${who.firstName} is at ${who.phone}',
    icon: Ph.phoneFill,
    tone: Tone.neutral,
    stay: const Duration(seconds: 6),
  );
}
