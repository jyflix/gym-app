import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';

/// Writes a post for everyone in the club. Returns whether it was sent.
Future<bool> shareSomething(BuildContext context) async =>
    await showKSheet<bool>(
      context,
      title: 'Tell the club',
      builder: (context) => const _Share(),
    ) ??
    false;

class _Share extends ConsumerStatefulWidget {
  const _Share();

  @override
  ConsumerState<_Share> createState() => _ShareState();
}

class _ShareState extends ConsumerState<_Share> {
  static const _starts = ['First time I ', 'Anyone up for ', 'Thank you, '];
  static const _most = 180;

  final _text = TextEditingController();
  final _focus = FocusNode();
  int _misses = 0;

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _begin(String start) {
    _text.value = TextEditingValue(
      text: start,
      selection: TextSelection.collapsed(offset: start.length),
    );
    _focus.requestFocus();
  }

  void _share() {
    final done = attempt(
      context,
      () => ref.read(gymProvider.notifier).sharePost(_text.text),
      done: 'The club can see it now',
    );
    done ? Navigator.pop(context, true) : setState(() => _misses++);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Shake(
        times: _misses,
        child: KField(
          label: 'What happened?',
          hint: 'A new best, a good class, a question',
          controller: _text,
          focusNode: _focus,
          autofocus: true,
          maxLines: 4,
          maxLength: _most,
          capitalization: TextCapitalization.sentences,
        ),
      ),
      const V(Gap.sm),
      Wrap(
        spacing: Gap.sm,
        children: [
          for (final s in _starts)
            KChip('${s.trim()} …', selected: false, onTap: () => _begin(s)),
        ],
      ),
      const V(Gap.lg),
      KButton('Share', expand: true, onPressed: _share),
    ],
  );
}
