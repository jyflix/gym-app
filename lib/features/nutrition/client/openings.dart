import '../../../core/core.dart';
import '../../../data/data.dart';
import '../log/client_log.dart';
import '../log/words.dart';

/// A first sentence for a note, ready to be changed. [label] is what the chip
/// says.
typedef Opening = ({String label, String text});

/// Sentences that fit what was eaten [daysAgo], the most useful first.
List<Opening> openingsFor(GymState g, ClientLog log, int daysAgo) {
  final t = log.today;
  final day = DateTime(t.year, t.month, t.day - daysAgo);
  final when = dayWords(day);
  final eaten = log.daysAgo(daysAgo);
  final aim = log.target;
  final water = g.waterOn(log.id, day);
  final goal = log.plan.waterMl;
  final dry = daysAgo > 0 && goal > 0 && water < goal * .75;
  final out = <Opening>[];

  if (eaten == null) {
    out.add((
      label: 'Nothing logged',
      text: 'I don\'t see any food $when. Even a rough log helps me help you.',
    ));
  } else {
    final protein = (aim.protein - eaten.protein).round();
    final energy = aim.kcal - eaten.kcal;
    final far = energy.abs() > aim.kcal * .12;
    if (protein > aim.protein * .12 && daysAgo > 0) {
      final fix = proteinFor(log.profile.eating);
      out.add((
        label: 'More protein',
        text:
            'Protein was $protein g short $when. ${fix.name} at lunch brings ${fix.macros.protein.round()} g.',
      ));
    }
    if (daysAgo > 0 && !far && protein <= aim.protein * .12) {
      out.add((
        label: 'Well done',
        text: '${sentence(when)} was right on plan. More of that.',
      ));
    }
    if (daysAgo > 0 && far && energy > 0) {
      out.add((
        label: 'Eat a bit more',
        text:
            'You had ${_round(energy)} kcal less than planned $when. Too little makes you tired, not lean.',
      ));
    }
    if (daysAgo > 0 && far && energy < 0) {
      out.add((
        label: 'A bit over',
        text:
            '${sentence(when)} went ${_round(-energy)} kcal over. One day changes nothing, just carry on as planned.',
      ));
    }
    final missing = _missing(g.mealsOn(log.id, day), today: daysAgo == 0);
    if (missing != null) {
      out.add((
        label: 'Missing $missing',
        text: 'I don\'t see $missing $when. Skipped, or just not logged?',
      ));
    }
    if (daysAgo == 0) {
      out.add((
        label: 'Good start',
        text: 'Good start today. Keep the protein coming at dinner.',
      ));
    }
  }
  if (dry) {
    out.add((
      label: 'Water',
      text:
          'You had ${Fmt.plain(water / 1000, 2)} of ${Fmt.plain(goal / 1000, 2)} litres of water $when. Keep a bottle next to you.',
    ));
  }
  out.add((
    label: 'How is it going?',
    text: 'How do you feel on this plan? Tell me what is hard.',
  ));
  return out.take(5).toList();
}

String _round(double kcal) => Fmt.number((kcal / 50).round() * 50);

/// The first meal without an entry. Today only counts what should be over.
String? _missing(List<MealEntry> meals, {required bool today}) {
  final had = {for (final m in meals) m.slot};
  final last = had.fold(-1, (i, s) => s.index > i ? s.index : i);
  for (final slot in MealSlot.values) {
    if (slot == MealSlot.snack || had.contains(slot)) continue;
    if (today && slot.index > last) continue;
    return slot.label.toLowerCase();
  }
  return null;
}

/// The plainest food with a lot of protein that someone who eats [e] would eat.
Food proteinFor(Eating e) => foodById(switch (e) {
  Eating.everything => 'grilled_chicken',
  Eating.eggs => 'omelette',
  Eating.vegetarian => 'paneer_bhurji',
  Eating.vegan => 'soya_chunks',
});
