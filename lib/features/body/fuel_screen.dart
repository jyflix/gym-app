import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/actions.dart';
import '../../app/new_day.dart';
import '../../core/core.dart';
import '../../core/widgets/avatar.dart';
import '../../data/data.dart';
import 'fuel_hero.dart';
import 'meal_groups.dart';
import 'water_card.dart';

/// What should I eat next? The day as a dinner plate, water, and the four
/// meals.
class FuelScreen extends ConsumerStatefulWidget {
  const FuelScreen({super.key});

  @override
  ConsumerState<FuelScreen> createState() => _FuelScreenState();
}

class _FuelScreenState extends ConsumerState<FuelScreen> with NewDay {
  int _daysBack = 0;

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider);
    if (me == null) return const SizedBox.shrink();
    ref.watch(gymProvider.select((g) => g.dietNotes));
    final notes = ref.read(gymProvider).dietNotesFor(me.id);
    final today = now();
    final day = DateTime(today.year, today.month, today.day - _daysBack);
    final fresh = [
      for (final n in notes)
        if (today.difference(n.at).inHours < 72) n,
    ];
    return KScreen(
      title: 'Fuel',
      leading: const MeButton(),
      actions: [bell(context, ref)],
      hero: FuelHero(
        memberId: me.id,
        daysBack: _daysBack,
        onDaysBack: (d) => setState(() => _daysBack = d),
      ),
      children: [
        for (final n in fresh) _NewNote(key: ValueKey(n.id), note: n),
        WaterCard(memberId: me.id, day: day),
        MealGroups(memberId: me.id, day: day),
        _Nutritionist(
          memberId: me.id,
          // While all of them are on top there is nothing to look up.
          notes: notes.length > fresh.length ? notes : const [],
        ),
      ],
    );
  }
}

/// A fresh word from the nutritionist, on top of everything else.
class _NewNote extends ConsumerWidget {
  const _NewNote({super.key, required this.note});

  final DietNote note;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final by = ref.watch(gymProvider.select((g) => g.person(note.by)));
    return KCard(
      color: k.accentSoft,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PersonAvatar(look: by.look, size: 46),
          const H(Gap.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${by.firstName}, ${Fmt.ago(note.at)}',
                  style: KType.label.tint(k.accentInk),
                ),
                const V(3),
                Text(note.text, style: KType.body.tint(k.ink)),
                if (by.active)
                  Pressable(
                    onTap: () => context.push('/chat/${by.id}'),
                    scale: .95,
                    radius: 10,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(0, 14, 16, 13),
                      child: Text(
                        'Reply',
                        style: KType.label.tint(k.accentInk),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The way to a person who knows about food, and to what they wrote before.
class _Nutritionist extends ConsumerWidget {
  const _Nutritionist({required this.memberId, required this.notes});

  final String memberId;

  /// Newest first.
  final List<DietNote> notes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final who = ref.watch(
      gymProvider.select((g) => g.nutritionistOf(memberId)),
    );
    if (who == null && notes.isEmpty) return const SizedBox.shrink();
    return KGroup(
      children: [
        if (who != null)
          KRow(
            leading: PersonAvatar(look: who.look, size: 46),
            title: 'Ask ${who.firstName} about food',
            subtitle: 'Nutritionist at the club',
            trailing: const IconWell(Ph.chatCircleFill, tone: Tone.accent),
            onTap: () => context.push('/chat/${who.id}'),
          ),
        if (notes.isNotEmpty) _notesRow(context, ref.read(gymProvider)),
      ],
    );
  }

  Widget _notesRow(BuildContext context, GymState gym) {
    final names = {for (final n in notes) gym.person(n.by).firstName};
    final title = names.length == 1
        ? 'Notes from ${names.single}'
        : 'Notes about your food';
    return KRow(
      leading: const SizedBox(
        width: 46,
        child: Center(child: IconWell(Ph.notepadFill)),
      ),
      title: title,
      subtitle: notes.first.text,
      subtitleLines: 1,
      onTap: () => showKSheet<void>(
        context,
        title: title,
        builder: (context) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Gap.xl,
          children: [
            for (final n in notes)
              _OldNote(
                n,
                by: names.length == 1 ? null : gym.person(n.by).firstName,
              ),
          ],
        ),
      ),
    );
  }
}

/// A note in full, with the day it was written.
class _OldNote extends StatelessWidget {
  const _OldNote(this.note, {this.by});

  final DietNote note;

  /// Who wrote it. Null when the title says so already.
  final String? by;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final day = Fmt.date(note.at);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          by == null ? day : '$by, $day',
          style: KType.label.tint(k.accentInk),
        ),
        const V(3),
        Text(note.text, style: KType.body.tint(k.ink)),
      ],
    );
  }
}
