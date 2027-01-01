import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/format.dart';
import 'gym_state.dart';
import 'seed/seed.dart';
import 'session.dart';
import 'vault.dart';

/// What the app starts with: saved data, or a freshly opened club.
class const Boot({
  required final GymState gym,
  required final Session session,
  required final Vault vault,

  /// Raw device preferences, read by the app layer.
  final Map<String, dynamic> prefs = const {},
}) {
  /// Raise this when saved data from an older version can't be read any more.
  static const schema = 1;

  static Future<Boot> load(Vault vault) async {
    final saved = await vault.readAll();
    Map<String, dynamic> object(String key) {
      try {
        return (jsonDecode(saved[key] ?? '{}') as Map).cast();
      } catch (_) {
        return const {};
      }
    }

    final session = object('session');
    return Boot(
      vault: vault,
      gym: _readGym(saved) ?? seedGym(now()),
      session: Session(
        personId: session['personId'] as String?,
        welcomed: session['welcomed'] as bool? ?? false,
      ),
      prefs: object('prefs'),
    );
  }

  static GymState? _readGym(Map<String, String> saved) {
    if (saved['schema'] != '$schema') return null;
    try {
      // Every shelf replaces its part of a fresh club, so a missing one is not
      // a problem.
      var gym = seedGym(now());
      for (final shelf in gymShelves) {
        final raw = saved['gym.${shelf.key}'];
        if (raw == null) return null;
        gym = shelf.read(gym, jsonDecode(raw) as Object);
      }
      return gym;
    } catch (e) {
      debugPrint('KNURL could not read the saved club and starts fresh: $e');
      return null;
    }
  }
}

/// Filled in by `main` before the first frame.
final bootProvider = Provider<Boot>(
  (ref) => throw StateError('bootProvider needs an override'),
);
