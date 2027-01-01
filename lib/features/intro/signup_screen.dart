import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/actions.dart';
import '../../core/core.dart';
import '../../core/widgets/avatar.dart';
import '../../data/data.dart';
import 'code_entry.dart';

enum _Step { name, code, look }

/// Creates an account in three short steps: who you are, the code, your
/// portrait.
class SignupScreen extends ConsumerStatefulWidget {
  const SignupScreen({super.key});

  @override
  ConsumerState<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends ConsumerState<SignupScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  _Step _step = _Step.name;
  AvatarLook _look = const AvatarLook(hair: 2, top: 0);

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  String get _first => _name.text.trim().split(' ').first;

  void _continue() {
    if (!_form.currentState!.validate()) {
      Haptics.fire(Haptic.heavy);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _step = _Step.code);
  }

  void _finish() {
    final person = ref
        .read(gymProvider.notifier)
        .register(name: _name.text, phone: _phone.text, look: _look);
    enterAs(context, ref, person.id);
  }

  /// To the name and number, with everything still filled in.
  void _back() {
    KToast.dismiss();
    setState(() => _step = _Step.name);
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _step == _Step.name,
    onPopInvokedWithResult: (popped, _) {
      if (!popped) _back();
    },
    child: _screen(),
  );

  Widget _screen() {
    return switch (_step) {
      _Step.name => KScreen(
        key: const ValueKey(_Step.name),
        title: 'Nice to meet you',
        subtitle: 'Two details and you are in.',
        bottom: KButton('Continue', expand: true, onPressed: _continue),
        children: [
          Form(
            key: _form,
            child: Column(
              children: [
                KField(
                  label: 'Your name',
                  controller: _name,
                  autofocus: true,
                  capitalization: TextCapitalization.words,
                  autofillHints: const [AutofillHints.name],
                  validator: (v) => (v ?? '').trim().length < 2
                      ? 'What should we call you?'
                      : null,
                ),
                const V(18),
                KField(
                  label: 'Mobile number',
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.telephoneNumber],
                  helper: 'For your log-in code and booking changes.',
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp('[0-9+ ]')),
                    LengthLimitingTextInputFormatter(17),
                  ],
                  onSubmitted: (_) => _continue(),
                  validator: (v) =>
                      (v ?? '').replaceAll(RegExp('[^0-9]'), '').length < 10
                      ? 'A mobile number has at least 10 digits.'
                      : null,
                ),
              ],
            ),
          ),
        ],
      ),
      _Step.code => KScreen(
        key: const ValueKey(_Step.code),
        title: 'Check your messages',
        leading: KIconButton(Ph.arrowLeft, label: 'Back', onPressed: _back),
        children: [
          CodeEntry(
            sentTo: _phone.text.trim(),
            onVerified: () => setState(() => _step = _Step.look),
          ),
        ],
      ),
      _Step.look => KScreen(
        key: const ValueKey(_Step.look),
        title: 'This is you, $_first',
        subtitle: 'People at the club see this portrait.',
        showBack: false,
        bottom: KButton('Looks good', expand: true, onPressed: _finish),
        children: [
          AvatarEditor(
            value: _look,
            onChanged: (look) => setState(() => _look = look),
          ),
        ],
      ),
    };
  }
}
