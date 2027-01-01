import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Where the app keeps its data between starts. Swap this for a server-backed
/// version to go live: nothing else in the app talks to storage.
abstract interface class Vault {
  /// Everything that was saved, by key.
  Future<Map<String, String>> readAll();
  Future<void> write(String key, String value);
  Future<void> clear();
}

/// Keeps data on the device.
class DeviceVault implements Vault {
  static const _prefix = 'knurl.';

  final _prefs = SharedPreferencesAsync();

  @override
  Future<Map<String, String>> readAll() async {
    try {
      final all = await _prefs.getAll();
      return {
        for (final e in all.entries)
          if (e.key.startsWith(_prefix) && e.value is String)
            e.key.substring(_prefix.length): e.value! as String,
      };
    } catch (e) {
      // Storage can be blocked, for example in a private browser window.
      debugPrint('KNURL could not read saved data: $e');
      return const {};
    }
  }

  @override
  Future<void> write(String key, String value) async {
    try {
      await _prefs.setString('$_prefix$key', value);
    } catch (e) {
      debugPrint('KNURL could not save $key: $e');
    }
  }

  @override
  Future<void> clear() async {
    try {
      final keys = await _prefs.getKeys();
      await _prefs.clear(
        allowList: {
          for (final k in keys)
            if (k.startsWith(_prefix)) k,
        },
      );
    } catch (e) {
      debugPrint('KNURL could not clear saved data: $e');
    }
  }
}

/// Forgets everything when the app closes. For tests.
class MemoryVault implements Vault {
  MemoryVault([Map<String, String>? data]) : data = {...?data};

  final Map<String, String> data;

  @override
  Future<Map<String, String>> readAll() async => {...data};

  @override
  Future<void> write(String key, String value) async => data[key] = value;

  @override
  Future<void> clear() async => data.clear();
}
