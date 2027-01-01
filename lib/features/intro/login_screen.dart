import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/actions.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'code_entry.dart';

/// Log in with a phone number or an email address, and a code.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _id = TextEditingController();
  Person? _person;

  @override
  void dispose() {
    _id.dispose();
    super.dispose();
  }

  static String _digits(String s) => s.replaceAll(RegExp('[^0-9]'), '');

  Person? _find(String input) {
    final text = input.trim().toLowerCase();
    final digits = _digits(text);
    for (final p in ref.read(gymProvider).people) {
      if (!p.active) continue;
      if (p.email.isNotEmpty && p.email.toLowerCase() == text) return p;
      // People leave out the country code.
      if (digits.length >= 10 && _digits(p.phone).endsWith(digits)) return p;
    }
    return null;
  }

  void _continue() {
    if (!_form.currentState!.validate()) {
      Haptics.fire(Haptic.heavy);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _person = _find(_id.text));
  }

  /// From the code to the number, with what was typed still there.
  void _back() {
    KToast.dismiss();
    setState(() => _person = null);
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _person == null,
    onPopInvokedWithResult: (popped, _) {
      if (!popped) _back();
    },
    child: _step(context),
  );

  Widget _step(BuildContext context) {
    final k = context.k;
    final person = _person;
    if (person != null) {
      return KScreen(
        title: 'Hi, ${person.firstName}',
        leading: KIconButton(Ph.arrowLeft, label: 'Back', onPressed: _back),
        children: [
          CodeEntry(
            sentTo: _id.text.trim(),
            onVerified: () => enterAs(context, ref, person.id),
          ),
        ],
      );
    }
    return KScreen(
      title: 'Welcome back',
      subtitle: 'Use the number or email you signed up with.',
      bottom: KButton('Send me a code', expand: true, onPressed: _continue),
      children: [
        Form(
          key: _form,
          child: KField(
            label: 'Phone or email',
            controller: _id,
            autofocus: true,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            autofillHints: const [
              AutofillHints.telephoneNumber,
              AutofillHints.email,
            ],
            onSubmitted: (_) => _continue(),
            validator: (v) => _find(v ?? '') == null
                ? 'We don\'t know this one. Check it, or join below.'
                : null,
          ),
        ),
        KGroup(
          children: [
            KRow(
              title: 'Join the club',
              subtitle: 'It takes a minute. Your first class is free.',
              leading: const IconWell(Ph.handWaving),
              onTap: () => context.pushReplacement('/signup'),
            ),
            KRow(
              title: 'Use a demo account',
              subtitle: 'Try the app as a member, a trainer or the owner.',
              leading: const IconWell(Ph.identificationBadge),
              onTap: () => context.push('/rack'),
            ),
          ],
        ),
        Text(
          'This is a demo. Nothing you type leaves your phone.',
          style: KType.caption.tint(k.muted),
        ),
      ],
    );
  }
}
