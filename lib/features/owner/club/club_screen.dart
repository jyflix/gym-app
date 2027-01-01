import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../control/parts.dart';
import '../control/time_stepper.dart';
import 'crowd_scale.dart';
import 'currency.dart';
import 'name_plate.dart';

/// Name, hours, room and currency of the club.
class ClubScreen extends ConsumerStatefulWidget {
  const ClubScreen({super.key});

  @override
  ConsumerState<ClubScreen> createState() => _ClubScreenState();
}

class _ClubScreenState extends ConsumerState<ClubScreen> {
  /// What was changed and not saved yet. Null before the first change.
  GymInfo? _draft;
  late final Map<_Text, TextEditingController> _fields;

  @override
  void initState() {
    super.initState();
    final info = ref.read(gymProvider).info;
    _fields = {
      for (final f in _Text.values) f: TextEditingController(text: f.of(info)),
    };
  }

  @override
  void dispose() {
    for (final c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _edit(GymInfo Function(GymInfo info) change) =>
      setState(() => _draft = change(_draft ?? ref.read(gymProvider).info));

  void _save(GymInfo draft) {
    final saved = attempt(
      context,
      () => ref
          .read(gymProvider.notifier)
          .saveInfo(
            draft.copyWith(
              name: draft.name.trim(),
              tagline: draft.tagline.trim(),
              address: draft.address.trim(),
              phone: draft.phone.trim(),
              email: draft.email.trim(),
            ),
          ),
      done: 'Saved for everyone in the club',
    );
    if (!saved) return;
    FocusScope.of(context).unfocus();
    setState(() => _draft = null);
  }

  Future<void> _leave() async {
    final yes = await confirmSheet(
      context,
      title: 'Leave without saving?',
      body: 'What you changed about the club is not saved yet.',
      confirm: 'Leave',
      cancel: 'Keep editing',
    );
    if (!yes || !mounted) return;
    setState(() => _draft = null);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && context.canPop()) context.pop();
    });
  }

  @override
  Widget build(BuildContext context) {
    final info = ref.watch(gymProvider.select((g) => g.info));
    final may = ref.watch(canProvider(Permission.editClub));
    final now = _draft ?? info;
    final changed = !mapEquals(now.toJson(), info.toJson());
    return PopScope(
      canPop: !changed,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _leave();
      },
      child: KScreen(
        title: 'Club details',
        hero: may
            ? Padding(
                padding: const EdgeInsets.only(top: Gap.lg),
                child: NamePlate(name: now.name, line: now.tagline),
              )
            : null,
        bottom: may
            ? KButton(
                'Save',
                expand: true,
                haptic: Haptic.medium,
                onPressed: changed ? () => _save(now) : null,
              )
            : null,
        children: [
          if (!may)
            const OwnerMay(Permission.editClub, child: SizedBox.shrink())
          else ...[
            _Contact(fields: _fields, onChanged: _edit),
            _Hours(info: now, onChanged: _edit),
            _Room(info: now, onChanged: _edit),
            _Currency(info: now, onChanged: _edit),
          ],
          const _StartOver(),
        ],
      ),
    );
  }
}

typedef _Edit = void Function(GymInfo Function(GymInfo info) change);

/// The details you type.
enum _Text {
  name('Name', 'KNURL', 24),
  line('Line under the name', 'Get a grip.', 32),
  address('Address', 'Street, city and postcode', 90),
  phone('Phone', '+91 55501 00100', 20),
  email('Email', 'hello@knurl.example', 60);

  const _Text(this.label, this.hint, this.most);

  final String label;
  final String hint;
  final int most;

  String of(GymInfo i) => switch (this) {
    name => i.name,
    line => i.tagline,
    address => i.address,
    phone => i.phone,
    email => i.email,
  };

  GymInfo put(GymInfo i, String text) => switch (this) {
    name => i.copyWith(name: text),
    line => i.copyWith(tagline: text),
    address => i.copyWith(address: text),
    phone => i.copyWith(phone: text),
    email => i.copyWith(email: text),
  };
}

class _Contact extends StatelessWidget {
  const _Contact({required this.fields, required this.onChanged});

  final Map<_Text, TextEditingController> fields;
  final _Edit onChanged;

  @override
  Widget build(BuildContext context) => Column(
    spacing: Gap.lg,
    children: [
      for (final f in _Text.values)
        KField(
          label: f.label,
          controller: fields[f],
          hint: f.hint,
          maxLength: f.most,
          maxLines: f == _Text.address ? 2 : 1,
          capitalization: switch (f) {
            _Text.name || _Text.address => TextCapitalization.words,
            _Text.line => TextCapitalization.sentences,
            _ => TextCapitalization.none,
          },
          keyboardType: switch (f) {
            _Text.phone => TextInputType.phone,
            _Text.email => TextInputType.emailAddress,
            _Text.address => TextInputType.streetAddress,
            _ => null,
          },
          inputFormatters: [
            if (f == _Text.phone)
              FilteringTextInputFormatter.allow(RegExp('[0-9+() -]')),
          ],
          onChanged: (text) => onChanged((i) => f.put(i, text)),
        ),
    ],
  );
}

/// When someone is at the front desk.
class _Hours extends StatelessWidget {
  const _Hours({required this.info, required this.onChanged});

  final GymInfo info;
  final _Edit onChanged;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Section(
      title: 'Front desk hours',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          KGroup(
            children: [
              SettingRow(
                title: 'From',
                control: TimeStepper(
                  minute: info.staffedFrom,
                  label: 'opening time',
                  max: info.staffedTo - 60,
                  onChanged: (m) =>
                      onChanged((i) => i.copyWith(staffedFrom: m)),
                ),
              ),
              SettingRow(
                title: 'Until',
                control: TimeStepper(
                  minute: info.staffedTo,
                  label: 'closing time',
                  min: info.staffedFrom + 60,
                  onChanged: (m) => onChanged((i) => i.copyWith(staffedTo: m)),
                ),
              ),
            ],
          ),
          const V(Gap.md),
          Text(
            'Members can come in around the clock. Nobody is at the desk from '
            '${Fmt.minuteOfDay(info.staffedTo)} to '
            '${Fmt.minuteOfDay(info.staffedFrom)}.',
            style: KType.caption.size(14).tint(k.muted),
          ),
        ],
      ),
    );
  }
}

/// How many people fit, and what that makes of the word busy.
class _Room extends StatelessWidget {
  const _Room({required this.info, required this.onChanged});

  final GymInfo info;
  final _Edit onChanged;

  @override
  Widget build(BuildContext context) => Section(
    title: 'How many people fit',
    child: KCard(
      child: Column(
        children: [
          KStepper(
            value: info.capacity.toDouble(),
            label: 'people who fit',
            min: 10,
            max: 995,
            step: 5,
            onChanged: (v) => onChanged((i) => i.copyWith(capacity: v.round())),
          ),
          const V(Gap.lg),
          CrowdScale(capacity: info.capacity),
        ],
      ),
    ),
  );
}

class _Currency extends ConsumerWidget {
  const _Currency({required this.info, required this.onChanged});

  final GymInfo info;
  final _Edit onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final saved = ref.watch(gymProvider.select((g) => g.info.currency));
    // The dearest plan shows best how big numbers are written.
    final price = ref.watch(
      gymProvider.select(
        (g) => g.plans.fold(0, (top, p) => p.price > top ? p.price : top),
      ),
    );
    final money = Money.of(info);
    return Section(
      title: 'Currency',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          KSegmented<Money>(
            options: Money.values,
            value: money,
            labelOf: (m) => '${m.sign} ${m.label}',
            onChanged: (m) => onChanged(
              (i) => i.copyWith(currency: m.sign, locale: m.locale),
            ),
          ),
          const V(Gap.md),
          Text(
            info.currency == saved
                ? 'Prices look like ${money.write(price)}.'
                : 'Prices look like ${money.write(price)} then. Only the sign changes, no price is converted.',
            style: KType.caption.size(14).tint(k.muted),
          ),
        ],
      ),
    );
  }
}

/// Puts the demo back to its first day.
class _StartOver extends ConsumerWidget {
  const _StartOver();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    return Section(
      title: 'Start over',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'The demo club goes back to its first day, for every role. All you changed is gone, and you are logged out.',
            style: KType.body.tint(k.muted),
          ),
          const V(Gap.lg),
          HoldButton(
            'Hold to start over',
            icon: Ph.arrowCounterClockwise,
            danger: true,
            onDone: () => ref.read(gymProvider.notifier).resetDemo(),
          ),
        ],
      ),
    );
  }
}
