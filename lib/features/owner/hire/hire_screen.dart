import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../app/role_style.dart';
import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';
import '../people/words.dart';
import '../staff/pay_editor.dart';
import '../staff/shift_editor.dart';
import '../staff/staff_math.dart';
import 'job_defaults.dart';
import 'role_bar.dart';
import 'welcome.dart';

/// Adds someone to the team. Picking a role fills in the hours and pay that are
/// usual for it, so a name and a number are enough.
class HireScreen extends ConsumerStatefulWidget {
  const HireScreen({super.key});

  @override
  ConsumerState<HireScreen> createState() => _HireScreenState();
}

class _HireScreenState extends ConsumerState<HireScreen> {
  final _form = GlobalKey<FormState>();
  final _scroll = ScrollController();
  final _name = TextEditingController();
  final _title = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();

  Role? _role;
  StaffProfile _work = const StaffProfile(id: '', title: '');
  late AvatarLook _look = anyFace(math.Random());

  /// The portrait was drawn by hand, so the shirt stays as it is.
  bool _drawn = false;

  /// Goes up when someone forgets the role.
  int _missed = 0;
  Person? _hired;

  @override
  void dispose() {
    _scroll.dispose();
    _name.dispose();
    _title.dispose();
    _phone.dispose();
    _email.dispose();
    super.dispose();
  }

  String get _first => _name.text.trim().split(' ').first;

  void _pick(Role role) {
    final before = _role;
    setState(() {
      _role = role;
      _work = usualWork(ref.read(gymProvider), role);
      if (!_drawn) _look = anyFace(math.Random(), like: _look, role: role);
    });
    // Follows the role until someone types another title.
    if (_title.text.trim().isEmpty || _title.text == before?.label) {
      _title.text = role.label;
    }
  }

  String? _nameError(String? v) =>
      (v ?? '').trim().length < 2 ? 'What is their name?' : null;

  String? _phoneError(String? v) {
    final digits = (v ?? '').replaceAll(RegExp('[^0-9]'), '');
    if (digits.isEmpty) {
      return _email.text.trim().isEmpty
          ? 'Add a number or an email, so they can log in.'
          : null;
    }
    if (digits.length < 10) return 'A mobile number has at least 10 digits.';
    final taken = accountWith(ref.read(gymProvider), phone: v ?? '');
    return taken == null ? null : 'This number belongs to ${taken.name}.';
  }

  String? _emailError(String? v) {
    final text = (v ?? '').trim();
    if (text.isEmpty) return null;
    if (!RegExp(r'^\S+@\S+\.\S+$').hasMatch(text)) {
      return 'This does not look like an email address.';
    }
    final taken = accountWith(ref.read(gymProvider), email: text);
    return taken == null ? null : 'This address belongs to ${taken.name}.';
  }

  void _hire() {
    final role = _role;
    if (role == null) {
      setState(() => _missed++);
      _toTop();
      KToast.show(context, 'Put a plate on the bar first', tone: Tone.warn);
      return;
    }
    if (!(_form.currentState?.validate() ?? false)) {
      Haptics.fire(Haptic.heavy);
      _toForm();
      return;
    }
    FocusScope.of(context).unfocus();
    Person? person;
    final ok = attempt(
      context,
      () => person = ref
          .read(gymProvider.notifier)
          .hire(
            name: _name.text,
            role: role,
            work: _work.copyWith(title: _title.text.trim()),
            phone: _phone.text,
            email: _email.text,
            look: _look,
          ),
    );
    if (ok) setState(() => _hired = person);
  }

  void _toTop() => _scroll.animateTo(
    0,
    duration: Motion.reduced(context)
        ? const Duration(milliseconds: 1)
        : Motion.slow,
    curve: Motion.move,
  );

  void _toForm() {
    final form = _form.currentContext;
    if (form == null) return;
    Scrollable.ensureVisible(
      form,
      alignment: .14,
      duration: Motion.reduced(context)
          ? const Duration(milliseconds: 1)
          : Motion.slow,
      curve: Motion.move,
    );
  }

  Future<void> _draw() async {
    await showKSheet<void>(
      context,
      title: 'What do they look like?',
      builder: (context) => StatefulBuilder(
        builder: (context, redraw) => AvatarEditor(
          value: _look,
          padding: EdgeInsets.zero,
          onChanged: (look) {
            redraw(() => _look = look);
            setState(() => _drawn = true);
          },
        ),
      ),
      footer: (context) => KButton(
        'Looks right',
        expand: true,
        onPressed: () => Navigator.pop(context),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hired = _hired;
    if (hired != null) {
      return Welcome(key: const ValueKey('welcome'), person: hired);
    }
    if (!ref.watch(canProvider(Permission.manageStaff))) {
      return const KScreen(
        title: 'New on the team',
        children: [Needs(Permission.manageStaff, child: SizedBox.shrink())],
      );
    }
    final role = _role;
    final media = MediaQuery.of(context);
    // On a small phone the keyboard leaves no room for both field and button.
    final tight =
        media.viewInsets.bottom > 0 &&
        media.size.height - media.viewInsets.bottom < 420;
    return KScreen(
      key: const ValueKey('form'),
      controller: _scroll,
      title: switch (role) {
        null => 'New on the team',
        Role.owner => 'A new owner',
        Role.reception => 'New at the desk',
        _ => 'A new ${role.label.toLowerCase()}',
      },
      subtitle: role == null
          ? 'Put their plate on the bar.'
          : role == Role.owner
          ? 'Can do everything you can.'
          : role.blurb,
      hero: Padding(
        padding: KScreen.pagePadding(context).copyWith(top: 20),
        child: Shake(
          times: _missed,
          child: RoleBar(value: role, onChanged: _pick),
        ),
      ),
      bottom: tight
          ? null
          : ListenableBuilder(
              listenable: _name,
              builder: (context, _) => KButton(
                _first.isEmpty ? 'Add to the team' : 'Add $_first to the team',
                expand: true,
                haptic: Haptic.medium,
                onPressed: _hire,
              ),
            ),
      children: [
        Form(
          key: _form,
          child: Column(
            spacing: 18,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: KField(
                      label: 'Name',
                      controller: _name,
                      capitalization: TextCapitalization.words,
                      validator: _nameError,
                    ),
                  ),
                  const H(Gap.lg),
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: _Face(look: _look, onTap: _draw),
                  ),
                ],
              ),
              KField(
                label: 'Job title',
                controller: _title,
                hint: 'Head coach, evening shift',
                capitalization: TextCapitalization.sentences,
              ),
              KField(
                label: 'Mobile number',
                controller: _phone,
                keyboardType: TextInputType.phone,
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
                textInputAction: TextInputAction.done,
                helper: 'They log in with their number or their email.',
                validator: _emailError,
              ),
            ],
          ),
        ),
        AnimatedSize(
          duration: Motion.slow,
          curve: Motion.move,
          alignment: Alignment.topCenter,
          child: role == null
              ? const SizedBox(width: double.infinity)
              : _Terms(
                  work: _work,
                  role: role,
                  name: _first,
                  onChanged: (w) => setState(() => _work = w),
                ),
        ),
      ],
    );
  }
}

/// The portrait next to the name. Tap it to draw another one.
class _Face extends StatelessWidget {
  const _Face({required this.look, required this.onTap});

  final AvatarLook look;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Pressable(
      onTap: onTap,
      scale: .93,
      radius: 38,
      label: 'Change the portrait',
      child: SizedBox.square(
        dimension: 76,
        child: Stack(
          children: [
            // Lively, but the tap belongs to the button around it.
            IgnorePointer(child: LivingAvatar(look: look, size: 76)),
            Positioned(
              right: 0,
              bottom: 0,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: k.accent,
                  shape: BoxShape.circle,
                  border: Border.all(color: k.bg, width: 2),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(5),
                  child: Icon(Ph.pencilSimpleFill, size: 13, color: k.onAccent),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Hours and pay, filled in from the people who already do the job.
class _Terms extends StatelessWidget {
  const _Terms({
    required this.work,
    required this.role,
    required this.name,
    required this.onChanged,
  });

  final StaffProfile work;
  final Role role;
  final String name;
  final ValueChanged<StaffProfile> onChanged;

  @override
  Widget build(BuildContext context) {
    final who = name.isEmpty ? 'this person' : name;
    return Section(
      title: 'Hours and pay',
      child: KGroup(
        indent: 70,
        children: [
          KRow(
            title: hoursWords(work),
            subtitle: daysOffWords(work.daysOff).sentence,
            leading: const IconWell(Ph.clockFill),
            onTap: () async {
              final next = await editHours(
                context,
                work: work,
                name: who,
                plate: role.plate,
              );
              if (next != null) onChanged(next);
            },
          ),
          KRow(
            title: '${Fmt.money(work.monthlyPay)} a month',
            subtitle: earnsShare(role)
                ? 'Plus ${work.commission}% of ${Fmt.money(work.sessionRate)} per session'
                : 'Fixed pay',
            leading: const IconWell(Ph.coinsFill),
            onTap: () async {
              final next = await editPay(
                context,
                work: work,
                role: role,
                name: who,
              );
              if (next != null) onChanged(next);
            },
          ),
        ],
      ),
    );
  }
}
