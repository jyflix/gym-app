import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'mono.dart';
import 'quiz_choice.dart';
import 'quiz_numbers.dart';
import 'quiz_result.dart';
import 'turn.dart';

/// Seven questions, one at a time. Every answer puts a plate on the little bar
/// at the top; when it is full, the plan comes rolling in.
class QuizScreen extends ConsumerStatefulWidget {
  const QuizScreen({super.key});

  @override
  ConsumerState<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends ConsumerState<QuizScreen> {
  static const _questions = 7;

  int _at = 0;
  bool _forward = true;

  /// A choice was made and the next question is about to come.
  bool _leaving = false;

  Goal? _goal;
  Level? _level;
  Eating? _eating;
  int _days = 3;
  double _height = 168;
  double _kg = 68;
  double _born = 1998;

  @override
  void initState() {
    super.initState();
    final gym = ref.read(gymProvider);
    final me = ref.read(sessionProvider).personId ?? '';
    final kg = gym.weightOf(me);
    if (kg == null) return;
    // Everything they said last time is still there.
    final answers = gym.profileOf(me);
    _goal = answers.goal;
    _level = answers.level;
    _eating = answers.eating;
    _days = answers.weeklyGoal;
    _height = answers.heightCm.toDouble();
    _born = answers.birthYear.toDouble();
    _kg = kg.roundToDouble();
  }

  void _go(int to) => setState(() {
    _forward = to > _at;
    _leaving = false;
    _at = to;
  });

  void _next() {
    if (_at == _questions - 1) _save();
    _go(_at + 1);
  }

  void _back() {
    if (_leaving) return;
    if (_at == 0 || _at == _questions) {
      Navigator.of(context).pop();
    } else {
      _go(_at - 1);
    }
  }

  /// Shows the choice for a moment, then moves on by itself.
  Future<void> _choose(VoidCallback answer) async {
    if (_leaving) return;
    final from = _at;
    setState(() {
      answer();
      _leaving = true;
    });
    if (!Motion.reduced(context)) {
      await Future<void>.delayed(const Duration(milliseconds: 360));
    }
    if (mounted && _at == from) _next();
  }

  void _save() {
    final goal = _goal ?? Goal.fitter;
    final gym = ref.read(gymProvider);
    final store = ref.read(gymProvider.notifier);
    store.saveQuiz(
      profile: gym
          .profileOf(store.me.id)
          .copyWith(
            goal: goal,
            level: _level,
            eating: _eating,
            weeklyGoal: _days,
            heightCm: _height.round(),
            birthYear: _born.round(),
            targetKg: switch (goal) {
              Goal.leaner => (_kg * .94).roundToDouble(),
              Goal.muscle => (_kg * 1.05).roundToDouble(),
              _ => _kg,
            },
          ),
      kg: _kg,
    );
  }

  Widget _question(BuildContext context) => switch (_at) {
    0 => ChoiceQuestion(
      title: 'What do you want most?',
      leaving: _leaving,
      choices: [
        for (final g in Goal.values)
          (
            label: g.label,
            detail: g.blurb,
            motion: switch (g) {
              Goal.stronger => 'deadlift',
              Goal.muscle => 'dumbbell_curl',
              Goal.leaner => 'kettlebell_swing',
              Goal.fitter => 'run',
              Goal.mobile => 'warrior',
            },
            icon: null,
            selected: g == _goal,
            onTap: () => _choose(() => _goal = g),
          ),
      ],
    ),
    1 => ChoiceQuestion(
      title: 'Have you trained before?',
      leaving: _leaving,
      choices: [
        for (final l in Level.values)
          (
            label: l.label,
            detail: switch (l) {
              Level.beginner => 'We start with the basics',
              Level.intermediate => 'You know your way around',
              Level.advanced => 'You have your own belt',
            },
            motion: switch (l) {
              Level.beginner => 'walk',
              Level.intermediate => 'goblet_squat',
              Level.advanced => 'overhead_press',
            },
            icon: null,
            selected: l == _level,
            onTap: () => _choose(() => _level = l),
          ),
      ],
    ),
    2 => DaysQuestion(
      value: _days,
      onChanged: (v) => setState(() => _days = v),
      onNext: _next,
    ),
    3 => HeightQuestion(
      value: _height,
      onChanged: (v) => setState(() => _height = v),
      onNext: _next,
    ),
    4 => WeightQuestion(
      value: _kg,
      onChanged: (v) => setState(() => _kg = v),
      onNext: _next,
    ),
    5 => BirthQuestion(
      value: _born,
      onChanged: (v) => setState(() => _born = v),
      onNext: _next,
    ),
    6 => ChoiceQuestion(
      title: 'What do you eat?',
      leaving: _leaving,
      choices: [
        for (final e in Eating.values)
          (
            label: e.label,
            detail: null,
            motion: null,
            icon: switch (e) {
              Eating.everything => Ph.forkKnifeFill,
              Eating.eggs => Ph.eggFill,
              Eating.vegetarian => Ph.carrotFill,
              Eating.vegan => Ph.leafFill,
            },
            selected: e == _eating,
            onTap: () => _choose(() => _eating = e),
          ),
      ],
    ),
    _ => QuizResult(onDone: _back),
  };

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _at == 0 || _at == _questions,
    onPopInvokedWithResult: (popped, _) {
      if (!popped) _back();
    },
    child: AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Night(
        child: Builder(
          builder: (context) => Scaffold(
            backgroundColor: context.k.floor,
            body: RubberFloor(
              seed: 7,
              child: SafeArea(
                child: Column(
                  children: [
                    _Top(
                      plates: _at,
                      first: _at == 0 || _at == _questions,
                      onBack: _back,
                    ),
                    Expanded(
                      child: Turn(
                        at: _at,
                        forward: _forward,
                        child: _question(context),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// The way back, and the bar that gets a plate for every answer.
class _Top extends StatelessWidget {
  const _Top({required this.plates, required this.first, required this.onBack});

  final int plates;
  final bool first;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Padding(
      padding: KScreen.pagePadding(context).copyWith(top: 6, bottom: 6),
      child: Row(
        children: [
          KIconButton(
            first ? Ph.x : Ph.arrowLeft,
            label: first ? 'Close' : 'Back',
            color: k.onFloor,
            background: k.floorRaised,
            onPressed: onBack,
          ),
          const H(Gap.lg),
          Expanded(
            child: Semantics(
              label: 'Answered $plates of 7 questions',
              excludeSemantics: true,
              child: Barbell(
                perSide: List.filled(plates, 20),
                colors: List.filled(plates, Plate.white),
                height: 34,
              ),
            ),
          ),
          // As wide as the button, so the bar sits in the middle.
          const H(Gap.lg + 46),
        ],
      ),
    );
  }
}
