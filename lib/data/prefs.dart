import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/haptics.dart';
import '../domain/json.dart';
import 'boot.dart';

enum Appearance {
  system('Same as phone'),
  light('Light'),
  dark('Dark');

  const Appearance(this.label);

  final String label;
}

/// Choices that belong to this device, not to an account.
class const Prefs({
  final Appearance appearance = Appearance.system,
  final bool haptics = true,

  /// Calmer animations, on top of the system setting.
  final bool lessMotion = false,

  /// Keep the club moving by itself: people come and go, chats get answers.
  final bool liveClub = true,

  /// Start the rest timer after every set.
  final bool autoRest = true,

  /// Keep the screen on during a workout.
  final bool keepAwake = true,

  /// Names of the zones a new user has looked at on the tour.
  final List<String> toured = const [],
}) {
  new fromJson(Json j)
    : this(
        appearance: enumIn(
          Appearance.values,
          j['appearance'],
          Appearance.system,
        ),
        haptics: j['haptics'] as bool? ?? true,
        lessMotion: j['lessMotion'] as bool? ?? false,
        liveClub: j['liveClub'] as bool? ?? true,
        autoRest: j['autoRest'] as bool? ?? true,
        keepAwake: j['keepAwake'] as bool? ?? true,
        toured: stringsIn(j['toured']),
      );

  Json toJson() => {
    'appearance': appearance.name,
    'haptics': haptics,
    'lessMotion': lessMotion,
    'liveClub': liveClub,
    'autoRest': autoRest,
    'keepAwake': keepAwake,
    'toured': toured,
  };

  Prefs copyWith({
    Appearance? appearance,
    bool? haptics,
    bool? lessMotion,
    bool? liveClub,
    bool? autoRest,
    bool? keepAwake,
    List<String>? toured,
  }) => Prefs(
    appearance: appearance ?? this.appearance,
    haptics: haptics ?? this.haptics,
    lessMotion: lessMotion ?? this.lessMotion,
    liveClub: liveClub ?? this.liveClub,
    autoRest: autoRest ?? this.autoRest,
    keepAwake: keepAwake ?? this.keepAwake,
    toured: toured ?? this.toured,
  );
}

class PrefsStore extends Notifier<Prefs> {
  @override
  Prefs build() {
    final prefs = Prefs.fromJson(ref.read(bootProvider).prefs);
    Haptics.enabled = prefs.haptics;
    return prefs;
  }

  void change(Prefs Function(Prefs p) edit) {
    state = edit(state);
    Haptics.enabled = state.haptics;
    ref.read(bootProvider).vault.write('prefs', jsonEncode(state.toJson()));
  }
}

final prefsProvider = NotifierProvider<PrefsStore, Prefs>(PrefsStore.new);
