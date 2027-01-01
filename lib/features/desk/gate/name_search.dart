import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../../shared/person_picker.dart';
import '../member/plan_words.dart';
import '../scan/verdict_body.dart';

/// Looks like a search box and opens one: for everybody without their phone.
class NameSearch extends ConsumerWidget {
  const NameSearch({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    return Pressable(
      onTap: () async {
        final who = await pickVisitor(context, ref);
        if (who != null && context.mounted) checkInByHand(context, ref, who);
      },
      scale: .98,
      radius: Corner.control,
      label: 'Check someone in by name',
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: k.sunken,
          borderRadius: BorderRadius.circular(Corner.control),
        ),
        child: Row(
          children: [
            Icon(Ph.magnifyingGlass, size: 20, color: k.muted),
            const H(13),
            Expanded(
              child: Text(
                'Check in by name',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: KType.body.size(16).tint(k.faint),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Finds someone who stands at the desk, by name or number.
Future<Person?> pickVisitor(BuildContext context, WidgetRef ref) {
  final gym = ref.read(gymProvider);
  return pickPerson(
    context,
    title: 'Who is it?',
    people: [
      for (final p in gym.people)
        if (!p.role.isStaff && p.active) p,
    ]..sort((a, b) => a.name.compareTo(b.name)),
    note: (p) =>
        gym.isInside(p.id) ? presenceWords(gym, p.id) : planWords(gym, p).text,
  );
}
