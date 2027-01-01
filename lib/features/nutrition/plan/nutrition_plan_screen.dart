import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../log/client_log.dart';
import '../log/words.dart';
import 'amounts.dart';
import 'draft.dart';
import 'meal_ideas.dart';
import 'plan_hero.dart';
import 'plan_preview.dart';
import 'starters.dart';

/// Writes one client's meal plan: share out a plate, set the energy, add an
/// idea for every meal. Nothing leaves this screen until it is saved.
class NutritionPlanScreen extends ConsumerStatefulWidget {
  const NutritionPlanScreen({super.key, required this.id});

  final String id;

  @override
  ConsumerState<NutritionPlanScreen> createState() =>
      _NutritionPlanScreenState();
}

class _NutritionPlanScreenState extends ConsumerState<NutritionPlanScreen> {
  late PlanDraft _saved;
  late PlanDraft _draft;
  final _note = TextEditingController();

  /// The suggestion the plate shows. Null once something was changed by hand.
  Starter? _from;

  bool get _changed => !_draft.sameAs(_saved);

  @override
  void initState() {
    super.initState();
    final gym = ref.read(gymProvider);
    _draft = _saved = PlanDraft.of(gym.dietOf(widget.id));
    _note.text = _saved.note;
    _from = gym.diets.containsKey(widget.id) ? Starter.current : Starter.worked;
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _edit(PlanDraft next) => setState(() {
    _draft = next;
    _from = null;
  });

  void _put(PlanDraft draft, Starter? from) => setState(() {
    _draft = draft;
    _from = from;
    if (_note.text != draft.note) _note.text = draft.note;
  });

  void _start(Starter starter, Eating eating) {
    final was = _draft;
    final byHand = _from == null && _changed;
    _put(
      startFrom(
        starter,
        ref.read(gymProvider),
        widget.id,
        saved: _saved,
        now: _draft,
      ),
      starter,
    );
    // A tap should not cost anyone ten minutes of work.
    if (!byHand) return;
    KToast.show(
      context,
      'Started again from "${starter.labelFor(eating)}"',
      action: 'Undo',
      onAction: () {
        if (mounted) _put(was, null);
      },
    );
  }

  /// Someone else saved a plan for the same client.
  void _follow() {
    final gym = ref.read(gymProvider);
    if (_changed || gym.personOrNull(widget.id) == null) return;
    final plan = PlanDraft.of(gym.dietOf(widget.id));
    if (plan.sameAs(_saved)) return;
    _saved = plan;
    _put(plan, Starter.current);
  }

  void _save(Person who) {
    final ok = attempt(
      context,
      () => ref
          .read(gymProvider.notifier)
          .saveDiet(_draft.planFor(who.id, at: now())),
      done: '${who.firstName} has the new plan',
      icon: Ph.forkKnifeFill,
    );
    if (ok) _close();
  }

  Future<void> _leave(String name) async {
    final yes = await confirmSheet(
      context,
      title: 'Leave without saving?',
      body: '$name keeps the old plan, and your changes are gone.',
      confirm: 'Leave',
      cancel: 'Keep writing',
    );
    if (yes && mounted) _close();
  }

  /// Nothing is left to lose, so the way back is open.
  void _close() {
    setState(() => _saved = _draft);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.canPop() ? context.pop() : context.go('/nutrition/clients');
    });
  }

  @override
  Widget build(BuildContext context) {
    final log = ref.watch(clientLogProvider(logKey(widget.id)));
    ref.listen(
      gymProvider.select((g) => g.diets[widget.id]),
      (_, _) => _follow(),
    );
    final edits = ref.watch(canProvider(Permission.editDiets));
    final author = ref.watch(meProvider.select((p) => p?.firstName)) ?? '';
    if (log == null) return const _Gone();
    final who = log.who;
    final eating = log.profile.eating;
    final gutter = KScreen.pagePadding(context);
    return PopScope(
      canPop: !edits || !_changed,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _leave(who.firstName);
      },
      child: KScreen(
        title: '${whose(who.firstName)} plan',
        subtitle: goalWords(log.profile),
        hero: PlanHero(
          draft: _draft,
          upkeep: upkeepOf(ref.read(gymProvider), who.id),
          kg: log.weights.lastOrNull?.kg ?? log.profile.targetKg,
          onKcal: edits ? (v) => _edit(_draft.copyWith(kcal: v)) : null,
          onSplit: edits ? (s) => _edit(_draft.copyWith(split: s)) : null,
        ),
        bottom: !edits
            ? null
            : KButton(
                'Save plan',
                expand: true,
                haptic: Haptic.medium,
                onPressed: _changed || !log.hasPlan ? () => _save(who) : null,
              ),
        actions: [
          BarAction(
            Ph.eye,
            'How ${who.firstName} will see it',
            () => showPlanPreview(
              context,
              draft: _draft,
              who: who,
              author: edits ? author : null,
            ),
          ),
        ],
        children: [
          if (edits)
            Bleed(
              child: ChipBar<Starter?>(
                padding: gutter,
                options: [
                  for (final s in Starter.values)
                    if (s != Starter.current || log.hasPlan) s,
                ],
                value: _from,
                labelOf: (s) => s?.labelFor(eating) ?? '',
                onChanged: (s) => s == null ? null : _start(s, eating),
              ),
            )
          else
            Text(
              '"${Permission.editDiets.label}" is switched off for you, so this is only to read. The owner can switch it on under Control, Roles.',
              style: KType.body.tint(context.k.muted),
            ),
          Section(
            title: 'Every day',
            child: Amounts(draft: _draft, onChanged: edits ? _edit : null),
          ),
          Section(
            title: 'Meal ideas',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (log.profile.notes.isNotEmpty) _Mind(log.profile.notes),
                MealIdeas(
                  meals: _draft.meals,
                  eating: eating,
                  onChanged: edits
                      ? (slot, title, detail) =>
                            _edit(_draft.withMeal(slot, title, detail))
                      : null,
                ),
              ],
            ),
          ),
          if (edits)
            KField(
              label: 'A note to ${who.firstName}',
              controller: _note,
              maxLines: 4,
              maxLength: 300,
              hint: 'What matters most, in your own words.',
              capitalization: TextCapitalization.sentences,
              onChanged: (text) =>
                  setState(() => _draft = _draft.copyWith(note: text)),
            )
          else if (_draft.note.isNotEmpty)
            Section(
              title: 'A note to ${who.firstName}',
              child: Text(_draft.note, style: KType.body.tint(context.k.ink)),
            ),
        ],
      ),
    );
  }
}

/// Allergies and dislikes, where meals are made up.
class _Mind extends StatelessWidget {
  const _Mind(this.notes);

  final String notes;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(Ph.notepadFill, size: 17, color: k.accentInk),
          ),
          const H(Gap.sm),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: 'Good to know: ',
                    style: TextStyle(color: k.muted),
                  ),
                  TextSpan(text: notes),
                ],
              ),
              style: KType.body.tint(k.ink),
            ),
          ),
        ],
      ),
    );
  }
}

class _Gone extends StatelessWidget {
  const _Gone();

  @override
  Widget build(BuildContext context) => KScreen(
    children: [
      EmptyState(
        title: 'No such client',
        body: 'This account was closed or is not a member, so there is nobody to plan for.',
        action: 'All clients',
        onAction: () => context.go('/nutrition/clients'),
      ),
    ],
  );
}
