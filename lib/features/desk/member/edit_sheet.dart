import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';

/// Changes what the club knows about someone.
Future<void> editMember(BuildContext context, WidgetRef ref, Person who) {
  final form = GlobalKey<_DetailsState>();
  final profile = ref.read(gymProvider).profileOf(who.id);
  final contacts = ref.read(canProvider(Permission.viewContacts));
  return showKSheet<void>(
    context,
    title: 'Edit ${who.firstName}',
    builder: (_) =>
        _Details(key: form, who: who, profile: profile, contacts: contacts),
    footer: (_) => KButton(
      'Save',
      expand: true,
      onPressed: () => form.currentState?.save(),
    ),
  );
}

/// What is wrong with a name, or null.
String? nameError(String? v) =>
    (v ?? '').trim().length < 2 ? 'Write their name first.' : null;

/// What is wrong with a mobile number, or null.
String? phoneError(String? v) =>
    (v ?? '').replaceAll(RegExp('[^0-9]'), '').length < 10
    ? 'A mobile number has at least 10 digits.'
    : null;

/// Keeps anything but a phone number out of a field.
final phoneInput = [
  FilteringTextInputFormatter.allow(RegExp('[0-9+ ]')),
  LengthLimitingTextInputFormatter(17),
];

class _Details extends ConsumerStatefulWidget {
  const _Details({
    super.key,
    required this.who,
    required this.profile,
    required this.contacts,
  });

  final Person who;
  final MemberProfile profile;

  /// Whether this role may see how to reach people.
  final bool contacts;

  @override
  ConsumerState<_Details> createState() => _DetailsState();
}

class _DetailsState extends ConsumerState<_Details> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.who.name);
  late final _phone = TextEditingController(text: widget.who.phone);
  late final _email = TextEditingController(text: widget.who.email);
  late final _emergency = TextEditingController(text: widget.profile.emergency);
  late final _notes = TextEditingController(text: widget.profile.notes);

  @override
  void dispose() {
    for (final c in [_name, _phone, _email, _emergency, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  static String? _emailError(String? v) {
    final text = (v ?? '').trim();
    return text.isEmpty || RegExp(r'^\S+@\S+\.\S+$').hasMatch(text)
        ? null
        : 'This does not look like an email address.';
  }

  void save() {
    if (!(_form.currentState?.validate() ?? false)) {
      Haptics.fire(Haptic.heavy);
      return;
    }
    final gym = ref.read(gymProvider);
    final store = ref.read(gymProvider.notifier);
    // On top of what is there now, not of what was there when this opened.
    final who = gym.person(widget.who.id);
    final ok = attempt(context, () {
      store
        ..savePerson(
          who.copyWith(
            name: _name.text.trim(),
            phone: _phone.text.trim(),
            email: _email.text.trim(),
          ),
        )
        ..saveProfile(
          gym
              .profileOf(who.id)
              .copyWith(
                emergency: _emergency.text.trim(),
                notes: _notes.text.trim(),
              ),
        );
    }, done: 'Saved');
    if (ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Form(
    key: _form,
    child: Column(
      spacing: 18,
      children: [
        KField(
          label: 'Name',
          controller: _name,
          capitalization: TextCapitalization.words,
          validator: nameError,
        ),
        if (widget.contacts) ...[
          KField(
            label: 'Mobile number',
            controller: _phone,
            keyboardType: TextInputType.phone,
            inputFormatters: phoneInput,
            validator: phoneError,
          ),
          KField(
            label: 'Email',
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            validator: _emailError,
          ),
          KField(
            label: 'Emergency contact',
            controller: _emergency,
            hint: 'Name and number',
            capitalization: TextCapitalization.words,
          ),
        ],
        KField(
          label: 'Notes for the team',
          controller: _notes,
          hint: 'Injuries, habits, what helps',
          maxLines: 3,
          maxLength: 300,
          capitalization: TextCapitalization.sentences,
        ),
      ],
    ),
  );
}
