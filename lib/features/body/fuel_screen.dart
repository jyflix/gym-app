import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/actions.dart';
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

class _FuelScreenState extends ConsumerState<FuelScreen> {
  int _daysBack = 0;

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider);
    if (me == null) return const SizedBox.shrink();
    final note = ref.watch(
      gymProvider.select((g) => g.dietNotesFor(me.id).firstOrNull),
    );
    final today = now();
    final day = DateTime(today.year, today.month, today.day - _daysBack);
    final isNew = note != null && today.difference(note.at).inHours < 72;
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
        if (isNew) _NewNote(note: note),
        WaterCard(memberId: me.id, day: day),
        MealGroups(memberId: me.id, day: day),
        if (!isNew) _Nutritionist(memberId: me.id, last: note),
      ],
    );
  }
}

/// A fresh word from the nutritionist, on top of everything else.
class _NewNote extends ConsumerWidget {
  const _NewNote({required this.note});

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
                Pressable(
                  onTap: () => context.push('/chat/${by.id}'),
                  scale: .95,
                  radius: 10,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(0, 14, 16, 13),
                    child: Text('Reply', style: KType.label.tint(k.accentInk)),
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

/// The way to a person who knows about food.
class _Nutritionist extends ConsumerWidget {
  const _Nutritionist({required this.memberId, required this.last});

  final String memberId;
  final DietNote? last;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final who = ref.watch(
      gymProvider.select(
        (g) =>
            g.personOrNull(g.profileOf(memberId).nutritionistId) ??
            g.withRole(Role.nutritionist).firstOrNull,
      ),
    );
    if (who == null) return const SizedBox.shrink();
    return KGroup(
      children: [
        KRow(
          leading: PersonAvatar(look: who.look, size: 46),
          title: 'Ask ${who.firstName} about food',
          subtitle: last?.text ?? 'Nutritionist at the club',
          trailing: const IconWell(Ph.chatCircleFill, tone: Tone.accent),
          onTap: () => context.push('/chat/${who.id}'),
        ),
      ],
    );
  }
}
