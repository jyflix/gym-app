import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/domain.dart';
import 'gym_queries.dart';
import 'gym_store.dart';
import 'prefs.dart';
import 'seed/seed.dart';
import 'session.dart';

/// People who are writing to the signed-in person right now.
class TypingNow extends Notifier<Set<String>> {
  @override
  Set<String> build() => const {};

  void start(String id) => state = {...state, id};
  void stop(String id) => state = {...state}..remove(id);
  void clear() => state = const {};
}

final typingProvider = NotifierProvider<TypingNow, Set<String>>(TypingNow.new);

/// Makes the demo feel like a real evening at the club: someone comes or goes
/// every few seconds, and people answer your messages. Switched off in Settings,
/// and not needed once the app talks to a real server.
class LiveClub {
  LiveClub(this._ref) {
    _ref.listen<bool>(
      prefsProvider.select((p) => p.liveClub),
      (_, on) => on ? _start() : pause(),
      fireImmediately: true,
    );
    _ref.listen<int>(gymProvider.select((g) => g.messages.length), (
      before,
      after,
    ) {
      if (before != null && after > before) _maybeAnswer();
    });
    _ref.onDispose(_stop);
  }

  final Ref _ref;
  final _rng = math.Random();
  Timer? _beat;
  final Set<Timer> _replies = {};

  void _start() {
    _beat?.cancel();
    _beat = Timer(Duration(milliseconds: 7000 + _rng.nextInt(9000)), () {
      if (_ref.read(sessionProvider).personId != null) {
        _ref
            .read(gymSaverProvider)
            .quietly(() => _ref.read(gymProvider.notifier).liveBeat(_rng));
      }
      _start();
    });
  }

  void _stop() {
    _beat?.cancel();
    _beat = null;
    for (final t in _replies) {
      t.cancel();
    }
    _replies.clear();
  }

  /// Pause while the app is in the background.
  void pause() {
    _stop();
    // Whoever was writing would do so forever.
    if (_ref.read(typingProvider).isNotEmpty) {
      _ref.read(typingProvider.notifier).clear();
    }
  }

  void resume() {
    if (!_ref.read(prefsProvider).liveClub) return;
    _start();
    // The answer that was on its way.
    _maybeAnswer();
  }

  void _maybeAnswer() {
    if (!_ref.read(prefsProvider).liveClub) return;
    final gym = _ref.read(gymProvider);
    final me = _ref.read(sessionProvider).personId;
    final last = gym.messages.lastOrNull;
    if (last == null || last.from != me) return;
    final other = gym.person(last.to);
    // The demo member and people who signed up speak for themselves.
    if (!other.role.isStaff && !demoCrowd.contains(other.id)) return;
    _later(1100, () {
      // They open the message before they start to write.
      _ref.read(gymProvider.notifier).readThread(last.from, reader: other.id);
      _ref.read(typingProvider.notifier).start(other.id);
      _later(1500 + last.text.length * 14 + _rng.nextInt(900), () {
        _ref.read(typingProvider.notifier).stop(other.id);
        if (_ref.read(sessionProvider).personId != me) return;
        _ref
            .read(gymProvider.notifier)
            .sendMessage(me!, _answer(last.text, other), from: other.id);
      });
    });
  }

  void _later(int ms, void Function() run) {
    late final Timer t;
    t = Timer(Duration(milliseconds: ms), () {
      _replies.remove(t);
      run();
    });
    _replies.add(t);
  }

  String _answer(String text, Person by) {
    final q = text.toLowerCase();
    bool has(List<String> words) => words.any(q.contains);
    final lines = switch (by.role) {
      Role.trainer =>
        has(['pain', 'hurt', 'sore', 'injur'])
            ? const [
                'Skip that lift today. Do the warm-up, then show me where it hurts.',
                'Sore is fine, sharp is not. Which one is it?',
              ]
            : has(['weight', 'heavy', 'kg', 'light'])
            ? const [
                'If all reps looked the same, add 2.5 kg next time.',
                'Keep the weight and make every rep look boring. Then we go up.',
              ]
            : has(['book', 'session', 'time', 'when'])
            ? const [
                'Pick any free slot in my calendar, I will confirm it.',
                'Mornings are quiet this week. Have a look at my free times.',
              ]
            : const [
                'Good. Log it, and we look at it together next time.',
                'Nice. Sleep well, that is where it happens.',
                'Got it. I will put that in your programme.',
              ],
      Role.nutritionist =>
        has(['protein', 'eat', 'dinner', 'breakfast', 'snack'])
            ? const [
                'Aim for a palm of protein at every meal. Dal plus curd works too.',
                'That works. Keep the portion the size of your fist.',
              ]
            : const [
                'Thanks for telling me. Keep logging, I check it on Friday.',
                'Small steps. Change one meal this week, not all four.',
              ],
      Role.reception =>
        has(['sauna', 'open', 'hour', 'late'])
            ? const [
                'The sauna is open until midnight. Towels are at the desk.',
              ]
            : has(['tour', 'visit', 'trial', 'class'])
            ? const [
                'Happy to show you around. Pick a time in the app and I will wait for you.',
              ]
            : const [
                'Done! Anything else?',
                'Sure, I will take care of it.',
                'Come by the desk when you are in, we sort it out.',
              ],
      Role.technician => const [
        'On my list. I will have a look before lunch.',
        'Thanks, good eye. Fixing it today.',
      ],
      Role.owner => const [
        'Thank you. Let us talk about it at the team breakfast.',
        'Good call. Go ahead.',
      ],
      _ => const [
        'Great, thank you!',
        'Perfect, see you at the gym.',
        'Okay, I will try that tomorrow.',
        'Haha, my legs still hurt from last time.',
      ],
    };
    return lines[_rng.nextInt(lines.length)];
  }
}

final liveClubProvider = Provider<LiveClub>(LiveClub.new);
