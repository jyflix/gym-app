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

  /// The parts of [gym] that came from the device, by shelf. They don't have to
  /// be saved again.
  final Map<String, Object> onDevice = const {},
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
    final (gym, onDevice) = _readGym(saved);
    return Boot(
      vault: vault,
      gym: gym,
      onDevice: onDevice,
      session: Session(
        personId: session['personId'] as String?,
        welcomed: session['welcomed'] as bool? ?? false,
      ),
      prefs: object('prefs'),
    );
  }

  /// The club as it was saved, and which parts of it were. What is missing or
  /// damaged comes from a fresh club and doesn't take the rest with it.
  static (GymState, Map<String, Object>) _readGym(Map<String, String> saved) {
    if (saved['schema'] != '$schema') return (seedGym(now()), const {});
    var gym = GymState.empty;
    final onDevice = <String, Object>{};
    for (final shelf in gymShelves) {
      try {
        gym = shelf.read(gym, jsonDecode(saved['gym.${shelf.key}']!) as Object);
        onDevice[shelf.key] = shelf.pick(gym);
      } catch (e) {
        debugPrint('KNURL could not read the saved ${shelf.key}: $e');
      }
    }
    if (onDevice.length < gymShelves.length) {
      // Takes longer than all the reading, so only when it has to be.
      final fresh = seedGym(now());
      for (final shelf in gymShelves) {
        if (onDevice.containsKey(shelf.key)) continue;
        gym = shelf.read(gym, jsonDecode(shelf.encode(fresh)) as Object);
      }
    }
    return (gym, onDevice);
  }
}

/// Filled in by `main` before the first frame.
final bootProvider = Provider<Boot>(
  (ref) => throw StateError('bootProvider needs an override'),
);
