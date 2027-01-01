import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/data.dart';

/// Words that were typed but not sent, by the person they are for. Kept until
/// the app closes or someone else logs in.
class ChatDrafts extends Notifier<Map<String, String>> {
  @override
  Map<String, String> build() {
    ref.watch(sessionProvider.select((s) => s.personId));
    return const {};
  }

  void keep(String personId, String words) {
    if ((state[personId] ?? '') == words) return;
    state = {...state, personId: words}
      ..removeWhere((_, w) => w.trim().isEmpty);
  }
}

final chatDraftsProvider = NotifierProvider<ChatDrafts, Map<String, String>>(
  ChatDrafts.new,
);
