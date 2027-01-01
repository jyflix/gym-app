import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Where the app keeps its data between starts. Swap this for a server-backed
/// version to go live: nothing else in the app talks to storage.
abstract interface class Vault {
  /// Everything that was saved under keys that start with [prefix].
  Future<Map<String, String>> readAll([String prefix = '']);
  Future<void> write(String key, String value);
  Future<void> clear();
}

/// Keeps data on the device.
class DeviceVault implements Vault {
  static const _prefix = 'knurl.';

  final _prefs = SharedPreferencesAsync();

  Future<Set<String>> _keys([String prefix = '']) async => {
    for (final k in await _prefs.getKeys())
      if (k.startsWith('$_prefix$prefix')) k,
  };

  @override
  Future<Map<String, String>> readAll([String prefix = '']) async {
    try {
      final all = await _prefs.getAll(allowList: await _keys(prefix));
      return {
        for (final e in all.entries)
          if (e.value case final String value)
            e.key.substring(_prefix.length): value,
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
      await _prefs.clear(allowList: await _keys());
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
  Future<Map<String, String>> readAll([String prefix = '']) async => {
    for (final e in data.entries)
      if (e.key.startsWith(prefix)) e.key: e.value,
  };

  @override
  Future<void> write(String key, String value) async => data[key] = value;

  @override
  Future<void> clear() async => data.clear();
}
