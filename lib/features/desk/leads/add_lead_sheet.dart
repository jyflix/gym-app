import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';

/// Writes down someone who walked in or called. Returns whether they were added.
Future<bool> addSomeone(BuildContext context) async {
  final added = await showKSheet<bool>(
    context,
    title: 'Who is it?',
    builder: (_) => const _AddForm(),
  );
  return added ?? false;
}

class _AddForm extends ConsumerStatefulWidget {
  const _AddForm();

  @override
  ConsumerState<_AddForm> createState() => _AddFormState();
}

class _AddFormState extends ConsumerState<_AddForm> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  LeadSource _source = LeadSource.walkIn;
  Goal _goal = Goal.fitter;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _add() {
    final name = Fmt.firstName(_name.text.trim());
    final ok = attempt(
      context,
      () => ref
          .read(gymProvider.notifier)
          .addLead(
            name: _name.text,
            phone: _phone.text,
            source: _source,
            goal: _goal,
          ),
      done: '$name is on the board',
    );
    if (ok) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    Widget question(String text) => Padding(
      padding: const EdgeInsets.only(top: Gap.lg, bottom: 2),
      child: Text(text, style: KType.label.tint(k.muted)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KField(
          label: 'Name',
          controller: _name,
          autofocus: true,
          capitalization: TextCapitalization.words,
          keyboardType: TextInputType.name,
          onChanged: (_) => setState(() {}),
        ),
        const V(14),
        KField(
          label: 'Phone',
          controller: _phone,
          keyboardType: TextInputType.phone,
          textInputAction: TextInputAction.done,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp('[0-9+ ]')),
          ],
        ),
        question('What do they want?'),
        Wrap(
          spacing: Gap.sm,
          children: [
            for (final g in Goal.values)
              KChip(
                g.label,
                selected: g == _goal,
                onTap: () => setState(() => _goal = g),
              ),
          ],
        ),
        question('How did they find us?'),
        Wrap(
          spacing: Gap.sm,
          children: [
            // People who come through the app add themselves.
            for (final s in LeadSource.values)
              if (s != LeadSource.app)
                KChip(
                  s.label,
                  selected: s == _source,
                  onTap: () => setState(() => _source = s),
                ),
          ],
        ),
        const V(Gap.xl),
        KButton(
          'Add to the board',
          expand: true,
          onPressed: _name.text.trim().isEmpty ? null : _add,
        ),
      ],
    );
  }
}
