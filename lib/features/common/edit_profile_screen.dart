import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/actions.dart';
import '../../core/core.dart';
import '../../core/widgets/avatar.dart';
import '../../data/data.dart';
import 'edit_training.dart';
import 'in_sight.dart';

enum _Part {
  portrait('Portrait'),
  details('Details'),
  training('Training');

  const _Part(this.label);

  final String label;
}

/// Change how others see you, how the club reaches you, and, when you train
/// here, what you train for.
class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _bio = TextEditingController();
  final _emergency = TextEditingController();
  AvatarLook _look = const AvatarLook();
  TrainingDraft _training = const TrainingDraft();

  _Part _part = _Part.portrait;
  Person? _me;
  bool _changed = false;

  @override
  void initState() {
    super.initState();
    final me = _me = ref.read(meProvider);
    if (me == null) return;
    final profile = ref.read(gymProvider).profileOf(me.id);
    _name.text = me.name;
    _phone.text = me.phone;
    _email.text = me.email;
    _bio.text = me.bio;
    _emergency.text = profile.emergency;
    _look = me.look;
    _training = TrainingDraft.of(profile);
    for (final field in _fields) {
      field.addListener(_compare);
    }
  }

  List<TextEditingController> get _fields => [
    _name,
    _phone,
    _email,
    _bio,
    _emergency,
  ];

  @override
  void dispose() {
    for (final field in _fields) {
      field.dispose();
    }
    super.dispose();
  }

  /// What the person would look like when saved now.
  Person _edited(Person p) => p.copyWith(
    name: _name.text.trim(),
    phone: _phone.text.trim(),
    email: _email.text.trim(),
    bio: _bio.text.trim(),
    look: _look,
  );

  MemberProfile _editedProfile(MemberProfile p) =>
      _training.on(p).copyWith(emergency: _emergency.text.trim());

  void _compare() {
    final me = ref.read(meProvider);
    if (me == null) return;
    final gym = ref.read(gymProvider);
    final profile = gym.profileOf(me.id);
    final person = _edited(me);
    final changed =
        (person.name, person.phone, person.email, person.bio, person.look) !=
            (me.name, me.phone, me.email, me.bio, me.look) ||
        _training != TrainingDraft.of(profile) ||
        _emergency.text.trim() != profile.emergency;
    if (changed != _changed) setState(() => _changed = changed);
  }

  void _change(VoidCallback edit) {
    setState(edit);
    _compare();
  }

  static String? _nameError(String? v) =>
      (v ?? '').trim().length < 2 ? 'What should we call you?' : null;

  static String? _phoneError(String? v) =>
      (v ?? '').replaceAll(RegExp('[^0-9]'), '').length < 10
      ? 'A mobile number has at least 10 digits.'
      : null;

  static String? _emailError(String? v) {
    final text = (v ?? '').trim();
    return text.isEmpty || RegExp(r'^\S+@\S+\.\S+$').hasMatch(text)
        ? null
        : 'This does not look like an email address.';
  }

  void _save() {
    final me = ref.read(meProvider);
    if (me == null) return;
    final wrong =
        _nameError(_name.text) ??
        _phoneError(_phone.text) ??
        _emailError(_email.text);
    if (wrong != null) {
      Haptics.fire(Haptic.heavy);
      setState(() => _part = _Part.details);
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _form.currentState?.validate(),
      );
      return;
    }
    FocusScope.of(context).unfocus();
    final store = ref.read(gymProvider.notifier);
    final saved = attempt(context, () {
      store.savePerson(_edited(me));
      if (!me.role.isStaff) {
        store.saveProfile(
          _editedProfile(ref.read(gymProvider).profileOf(me.id)),
        );
      }
    }, done: 'Saved');
    if (saved) _close();
  }

  void _close() {
    _compare();
    if (Navigator.canPop(context)) Navigator.pop(context);
  }

  Future<void> _askToLeave() async {
    final leave = await confirmSheet(
      context,
      title: 'Leave without saving?',
      body: 'Your changes would be lost.',
      confirm: 'Leave',
      cancel: 'Keep editing',
    );
    if (leave && mounted) _close();
  }

  @override
  Widget build(BuildContext context) {
    final me = _me;
    if (me == null) return const SizedBox.shrink();
    final media = MediaQuery.of(context);
    // On a small phone the keyboard leaves no room for both field and button.
    final tight =
        media.viewInsets.bottom > 0 &&
        media.size.height - media.viewInsets.bottom < 420;
    final parts = [
      _Part.portrait,
      _Part.details,
      if (!me.role.isStaff) _Part.training,
    ];
    return PopScope(
      canPop: !_changed,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _askToLeave();
      },
      child: KScreen(
        title: 'Edit profile',
        bottom: _changed && !tight
            ? KButton('Save', expand: true, onPressed: _save)
            : null,
        children: [
          KSegmented(
            options: parts,
            value: _part,
            labelOf: (p) => p.label,
            onChanged: (p) => setState(() => _part = p),
          ),
          Bleed(
            child: Reveal(
              key: ValueKey(_part),
              child: switch (_part) {
                _Part.portrait => AvatarEditor(
                  value: _look,
                  padding: KScreen.pagePadding(context),
                  onChanged: (look) => _change(() => _look = look),
                ),
                _Part.details => Padding(
                  padding: KScreen.pagePadding(context),
                  child: _details(me),
                ),
                _Part.training => Padding(
                  padding: KScreen.pagePadding(context),
                  child: EditTraining(
                    memberId: me.id,
                    value: _training,
                    onChanged: (t) => _change(() => _training = t),
                  ),
                ),
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _details(Person me) => InSight(
    button: _changed,
    child: Form(
      key: _form,
      child: Column(
        spacing: 18,
        children: [
          KField(
            label: 'Name',
            controller: _name,
            capitalization: TextCapitalization.words,
            autofillHints: const [AutofillHints.name],
            validator: _nameError,
          ),
          KField(
            label: 'Mobile number',
            controller: _phone,
            keyboardType: TextInputType.phone,
            autofillHints: const [AutofillHints.telephoneNumber],
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp('[0-9+ ]')),
              LengthLimitingTextInputFormatter(17),
            ],
            validator: _phoneError,
          ),
          KField(
            label: 'Email',
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            validator: _emailError,
          ),
          if (me.role.isStaff)
            KField(
              label: 'About you',
              controller: _bio,
              maxLines: 4,
              maxLength: 160,
              capitalization: TextCapitalization.sentences,
              helper: 'A line or two that members read on your page.',
            )
          else
            KField(
              label: 'Emergency contact',
              controller: _emergency,
              capitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
              hint: 'Name and number',
              helper: 'Who we call if something happens to you here.',
            ),
        ],
      ),
    ),
  );
}
