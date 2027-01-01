import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../../shared/person_picker.dart';
import '../log/client_log.dart';
import '../log/words.dart';
import '../plate/macro.dart';
import '../plate/split_plate.dart';
import 'food_facts.dart';

/// Everything about one food, and a way to recommend it.
Future<void> showFood(BuildContext context, Food food) => showKSheet<void>(
  context,
  title: food.name,
  subtitle: food.serving,
  builder: (_) => _FoodFacts(food: food),
);

class _FoodFacts extends ConsumerWidget {
  const _FoodFacts({required this.food});

  final Food food;

  Future<void> _suggest(BuildContext context, WidgetRef ref) async {
    final me = ref.read(sessionProvider).personId;
    if (me == null) return;
    final logs = ref.read(clientLogsProvider(logKey(me)));
    final meals = ref.read(canProvider(Permission.viewMeals));
    final fits = {
      for (final c in logs)
        if (suits(food, c.profile.eating)) c.id: c,
    };
    if (fits.isEmpty) {
      KToast.show(
        context,
        logs.isEmpty
            ? 'You have no clients yet.'
            : 'None of your clients eats ${midway(food.name)}.',
        tone: Tone.warn,
      );
      return;
    }
    final who = await pickPerson(
      context,
      title: 'Who would like it?',
      // The ones it helps most come first.
      people: [for (final c in _hungriest(fits.values.toList())) c.who],
      note: (p) => switch (fits[p.id]) {
        final c? when meals => weekText(c, short: true),
        final c? => c.profile.goal.label,
        null => null,
      },
      empty: 'Nobody by that name who eats this.',
    );
    if (who == null || !context.mounted) return;
    final sent = await _write(
      context,
      who,
      _pitch(food, meals ? fits[who.id] : null),
    );
    if (sent && context.mounted) Navigator.pop(context);
  }

  static List<ClientLog> _hungriest(List<ClientLog> clients) {
    double gap(ClientLog c) =>
        habitsOf(c)
            .where((h) => h.macro == Macro.protein && h.by < 0)
            .fold(0, (_, h) => h.share);
    return clients..sort((a, b) {
      final by = gap(a).compareTo(gap(b));
      return by != 0 ? by : a.who.name.compareTo(b.who.name);
    });
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final m = food.macros;
    final per = proteinPer100(food);
    final kind = FoodKind.of(food);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Semantics(
            excludeSemantics: true,
            label:
                '${m.kcal.round()} kilocalories, ${m.protein.round()} grams of protein, ${m.carbs.round()} of carbs, ${m.fat.round()} of fat',
            child: ServedPlate(
              macros: m,
              size: 232,
              words: [
                for (final part in Macro.values)
                  '${part.of(m).round()} g ${part.word}',
              ],
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(foodPicture(food), size: 26, color: Plate.white.onFill),
                  const V(2),
                  RollingNumber(
                    m.kcal.round(),
                    format: Fmt.number,
                    mass: Mass.kg25,
                    style: KType.hero.size(42).tint(Plate.white.onFill),
                  ),
                  Text('kcal', style: KType.label.tint(Plate.steel.inkOnLight)),
                ],
              ),
            ),
          ),
        ),
        const V(Gap.lg),
        Text(
          per < .1
              ? 'No protein to speak of.'
              : '${Fmt.plain(per)} g of protein in 100 kcal. ${_rank(per)}',
          textAlign: TextAlign.center,
          style: KType.body.tint(k.ink),
        ),
        const V(10),
        Center(
          child: StatusTag(kind.label, icon: kind.icon, tone: Tone.accent),
        ),
        const V(Gap.xl),
        KButton(
          'Suggest to a client',
          icon: Ph.paperPlaneTiltFill,
          expand: true,
          onPressed: () => _suggest(context, ref),
        ),
      ],
    );
  }

  static String _rank(double per) => switch (per) {
    >= 10 => 'That is a lot.',
    >= 6 => 'That is solid.',
    >= 3.5 => 'Add something with more next to it.',
    _ => 'Eat it for the energy.',
  };
}

/// A message that sells [food] to a client.
String _pitch(Food food, ClientLog? c) {
  final m = food.macros;
  final name = midway(food.name);
  final short = c == null
      ? null
      : habitsOf(c)
            .where((h) => h.macro == Macro.protein && h.by < 0)
            .firstOrNull;
  final facts =
      '${food.serving}, ${m.kcal.round()} kcal, ${m.protein.round()} g protein';
  return short != null && m.protein >= 10
      ? 'You are a bit short on protein. Try $name: $facts.'
      : 'Have you tried $name? $facts. I think you would like it.';
}

/// Shows the message before it goes out. Returns whether it was sent.
Future<bool> _write(BuildContext context, Person who, String text) async =>
    await showKSheet<bool>(
      context,
      title: 'To ${who.firstName}',
      builder: (_) => _Message(who: who, text: text),
    ) ??
    false;

class _Message extends ConsumerStatefulWidget {
  const _Message({required this.who, required this.text});

  final Person who;
  final String text;

  @override
  ConsumerState<_Message> createState() => _MessageState();
}

class _MessageState extends ConsumerState<_Message> {
  late final _text = TextEditingController(text: widget.text);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _send() {
    final who = widget.who;
    final router = GoRouter.of(context);
    final ok = attempt(
      context,
      () => ref.read(gymProvider.notifier).sendMessage(who.id, _text.text),
      done: 'Sent to ${who.firstName}',
      icon: Ph.paperPlaneTiltFill,
      action: 'Open chat',
      onAction: () => router.push('/chat/${who.id}'),
    );
    if (ok) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      KField(
        label: 'Your message',
        controller: _text,
        maxLines: 4,
        maxLength: 300,
        capitalization: TextCapitalization.sentences,
        onChanged: (_) => setState(() {}),
      ),
      const V(Gap.lg),
      KButton(
        'Send',
        icon: Ph.paperPlaneTiltFill,
        expand: true,
        onPressed: _text.text.trim().isEmpty ? null : _send,
      ),
    ],
  );
}
