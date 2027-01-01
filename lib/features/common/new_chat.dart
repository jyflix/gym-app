import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/data.dart';
import '../shared/person_picker.dart';
import 'presence.dart';

/// Asks who to write to and opens that conversation.
Future<void> startConversation(
  BuildContext context,
  WidgetRef ref, {
  bool replace = false,
}) async {
  final me = ref.read(meProvider);
  if (me == null) return;
  final gym = ref.read(gymProvider);
  final router = GoRouter.of(context);
  final someone = await pickPerson(
    context,
    title: 'Write to',
    people: contactsOf(gym, me),
    note: (p) => noteOn(gym, p),
  );
  if (someone == null) return;
  final route = '/chat/${someone.id}';
  replace ? router.pushReplacement(route) : router.push(route);
}

/// One line on a person for a list: what they do and whether they are here.
String noteOn(GymState gym, Person person) => [
  titleOf(gym, person),
  if (presenceOf(gym, person) case (here: _, :final text) when text.isNotEmpty)
    text,
].join(', ');
