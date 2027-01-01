import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../words.dart';
import 'bolt.dart';
import 'sheet_parts.dart';
import 'tighten_button.dart';

/// Asks what fixed [job] and closes it once the bolt is tight. Returns whether
/// it was closed.
Future<bool> finishJob(BuildContext context, WidgetRef ref, Ticket job) async {
  final store = ref.read(gymProvider.notifier);
  final gym = ref.read(gymProvider);
  final reporter = gym.person(job.reporterId);
  final mine = reporter.id == ref.read(meProvider)?.id;
  final draft = _Draft();
  final sure = await showKSheet<bool>(
    context,
    title: 'What fixed it?',
    subtitle: job.title,
    builder: (_) => _Form(job: job, draft: draft),
    footer: (context) => TightenButton(
      'Hold when it is fixed',
      turn: draft.turn,
      onTight: () => draft.close(context),
    ),
  );
  // Closing it while the tight bolt sits for a moment means yes as well.
  if (sure != true && !draft.tight) return false;
  final (words, cost) = (draft.summary, CostField.amountIn(draft.cost));
  // The sheet leaves first, so that everyone sees where the job goes.
  await Future<void>.delayed(const Duration(milliseconds: 220));
  if (!context.mounted) return false;
  return attempt(
    context,
    () => store.finishJob(job.id, fix: words, cost: cost),
    done: mine ? 'Fixed' : 'Fixed. ${reporter.firstName} has been told.',
  );
}

/// What is filled in so far. Lives as long as the sheet can be seen.
class _Draft {
  final Set<String> picked = {};
  final words = TextEditingController();
  final cost = TextEditingController();
  final turn = ValueNotifier<double>(0);
  Timer? _closing;

  /// The bolt has been tightened to the end.
  bool tight = false;

  /// "New part, cleaned and adjusted. The old one had a crack."
  String get summary => [
    sentence(joined(picked)),
    sentence(words.text),
  ].where((s) => s.isNotEmpty).join(' ');

  /// Lets the bolt sit for a moment before the sheet goes.
  void close(BuildContext context) {
    tight = true;
    _closing = Timer(const Duration(milliseconds: 620), () {
      // A sheet that is sliding away already would take the page below along.
      if (!context.mounted || !ModalRoute.of(context)!.isCurrent) return;
      Navigator.pop(context, true);
    });
  }

  void dispose() {
    _closing?.cancel();
    words.dispose();
    cost.dispose();
    turn.dispose();
  }
}

class _Form extends StatefulWidget {
  const _Form({required this.job, required this.draft});

  final Ticket job;
  final _Draft draft;

  @override
  State<_Form> createState() => _FormState();
}

class _FormState extends State<_Form> {
  static const _fixes = [
    'New part',
    'Tightened',
    'Cleaned',
    'Adjusted',
    'Greased',
    'Restarted',
  ];

  final _bolt = GlobalKey();

  _Draft get _draft => widget.draft;

  @override
  void initState() {
    super.initState();
    _draft.turn.addListener(_showBolt);
  }

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  /// On a small phone the bolt may have been scrolled away.
  void _showBolt() {
    final bolt = _bolt.currentContext;
    if (bolt == null || _draft.turn.value > .2) return;
    final page = Scrollable.maybeOf(context)?.position;
    if (page == null || page.pixels < 1 || page.isScrollingNotifier.value) {
      return;
    }
    Scrollable.ensureVisible(bolt, duration: Motion.base, curve: Motion.move);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _BoltOnFloor(key: _bolt, turn: _draft.turn),
      const V(Gap.md),
      QuickWords(
        words: _fixes,
        picked: _draft.picked,
        onTap: (w) => setState(() {
          if (!_draft.picked.remove(w)) _draft.picked.add(w);
        }),
      ),
      const V(Gap.md),
      KField(
        label: 'Anything else? You can leave this empty',
        controller: _draft.words,
        maxLines: 2,
        maxLength: 200,
        capitalization: TextCapitalization.sentences,
      ),
      const V(Gap.lg),
      CostField(
        controller: _draft.cost,
        helper: widget.job.cost > 0
            ? '${Fmt.money(widget.job.cost)} is on the job already.'
            : null,
      ),
    ],
  );
}

/// The last bolt of the job. It follows the thumb on the button, and lands with
/// a small bump.
class _BoltOnFloor extends StatelessWidget {
  const _BoltOnFloor({super.key, required this.turn});

  final ValueNotifier<double> turn;

  @override
  Widget build(BuildContext context) => FloorCard(
    padding: EdgeInsets.zero,
    child: SizedBox(
      height: 156,
      width: double.infinity,
      child: Center(
        child: ValueListenableBuilder(
          valueListenable: turn,
          builder: (context, v, _) => SpringBuilder(
            // Pressed down a little further by every turn, then let go.
            to: v >= 1 ? 0 : v * .05,
            mass: Mass.kg5,
            builder: (context, press, _) => Transform.scale(
              scale: 1 - press,
              child: Bolt(
                size: 104,
                loose: TightenButton.looseAt(v),
                trail: .6,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
