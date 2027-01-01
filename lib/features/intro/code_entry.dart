import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// Asks for the code from a text message. There is no real message in the demo,
/// so it drops in from the top of the screen and can fill itself in.
class CodeEntry extends StatefulWidget {
  const CodeEntry({super.key, required this.sentTo, required this.onVerified});

  final String sentTo;
  final VoidCallback onVerified;

  @override
  State<CodeEntry> createState() => _CodeEntryState();
}

class _CodeEntryState extends State<CodeEntry> {
  static const _length = 4;

  final _text = TextEditingController();
  final _focus = FocusNode();
  final _rng = math.Random();
  final List<Timer> _timers = [];
  late String _code;
  int _misses = 0;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _send();
  }

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _send() {
    _code = List.generate(_length, (_) => _rng.nextInt(10)).join();
    _timers.add(
      Timer(const Duration(milliseconds: 900), () {
        if (!mounted) return;
        KToast.show(
          context,
          'Demo text message: your KNURL code is $_code',
          icon: Ph.chatCircleTextFill,
          tone: Tone.neutral,
          action: 'Fill in',
          onAction: _fill,
          stay: const Duration(seconds: 7),
        );
      }),
    );
  }

  /// Types the code, one digit after another.
  void _fill() {
    if (!mounted) return;
    _text.clear();
    for (var i = 1; i <= _length; i++) {
      _timers.add(
        Timer(Duration(milliseconds: 110 * i), () {
          if (!mounted) return;
          _text.text = _code.substring(0, i);
          Haptics.fire(Haptic.select);
          _check(_text.text);
        }),
      );
    }
  }

  void _check(String value) {
    setState(() {});
    if (value.length < _length || _done) return;
    if (value == _code) {
      _done = true;
      _focus.unfocus();
      KToast.dismiss();
      _timers.add(
        Timer(const Duration(milliseconds: 420), () {
          if (mounted) widget.onVerified();
        }),
      );
    } else {
      setState(() => _misses++);
      _text.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final value = _text.text;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'We sent four digits to ${widget.sentTo}.',
          style: KType.body.tint(k.muted),
        ),
        const V(Gap.xl),
        Shake(
          times: _misses,
          child: Semantics(
            label: 'Code, ${value.length} of $_length digits entered',
            textField: true,
            child: Stack(
              children: [
                Row(
                  spacing: 12,
                  children: [
                    for (var i = 0; i < _length; i++)
                      _Digit(
                        digit: i < value.length ? value[i] : null,
                        active: i == value.length && _focus.hasFocus,
                        done: _done,
                      ),
                  ],
                ),
                Positioned.fill(
                  child: TextField(
                    controller: _text,
                    focusNode: _focus,
                    autofocus: true,
                    showCursor: false,
                    enableInteractiveSelection: false,
                    keyboardType: TextInputType.number,
                    autofillHints: const [AutofillHints.oneTimeCode],
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(_length),
                    ],
                    onChanged: _check,
                    style: const TextStyle(color: Colors.transparent),
                    decoration: const InputDecoration(
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const V(Gap.lg),
        AnimatedSwitcher(
          duration: Motion.base,
          child: _misses == 0
              ? const SizedBox(height: 20)
              : Text(
                  'That is not the code. Have another look at the message.',
                  key: ValueKey(_misses),
                  style: KType.caption.tint(k.bad),
                ),
        ),
        const V(Gap.sm),
        KButton(
          'Send it again',
          kind: KButtonKind.ghost,
          size: KButtonSize.medium,
          onPressed: _send,
        ),
      ],
    );
  }
}

class _Digit extends StatelessWidget {
  const _Digit({required this.digit, required this.active, required this.done});

  final String? digit;
  final bool active;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return AnimatedContainer(
      duration: Motion.base,
      width: 62,
      height: 74,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: done ? k.accent : k.sunken,
        borderRadius: BorderRadius.circular(Corner.control),
        border: Border.all(
          width: 2,
          color: active ? k.accentInk : Colors.transparent,
        ),
      ),
      child: digit == null
          ? null
          : TweenAnimationBuilder<double>(
              key: ValueKey(digit),
              tween: Tween(begin: 0, end: 1),
              duration: Motion.slow,
              curve: Curves.easeOutBack,
              builder: (context, v, child) =>
                  Transform.scale(scale: .5 + .5 * v, child: child),
              child: Text(
                digit!,
                style: KType.figure.size(34).tint(done ? k.onAccent : k.ink),
              ),
            ),
    );
  }
}
