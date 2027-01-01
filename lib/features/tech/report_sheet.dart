import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/actions.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'job/sheet_parts.dart';
import 'words.dart';

/// Puts a new problem on the list, right where the technician stands. Returns
/// whether there is a new job.
///
/// [words] is what is probably wrong. With [whole] it already names the thing,
/// and goes on the list as it is.
Future<bool> reportHere(
  BuildContext context,
  WidgetRef ref, {
  required Zone zone,
  Machine? machine,
  String words = '',
  bool whole = false,
}) async {
  final store = ref.read(gymProvider.notifier);
  final gym = ref.read(gymProvider);
  final report = await showKSheet<_Report>(
    context,
    title: 'What is wrong?',
    subtitle: machine?.name ?? zone.label,
    builder: (_) => _ReportForm(
      machines: machine != null
          ? const []
          : [
              for (final m in gym.machines)
                if (m.zone == zone) m,
            ],
      machine: machine,
      words: words,
    ),
  );
  if (report == null || !context.mounted) return false;
  final name = report.machine?.name ?? zone.label;
  final text = report.words.replaceFirst(RegExp(r'[.\s]+$'), '');
  final named = whole || text.toLowerCase().contains(name.toLowerCase());
  Ticket? job;
  final ok = attempt(
    context,
    () => job = store.reportIssue(
      title: named ? text : '$name, ${lower(text)}',
      zone: zone,
      machineId: report.machine?.id,
      priority: report.soon,
      unusable: report.down,
    ),
  );
  if (!ok) return false;
  KToast.show(
    context,
    'It is on your list',
    action: 'Open',
    onAction: () {
      final id = job?.id;
      if (id != null && context.mounted) context.push('/tech/job/$id');
    },
  );
  return true;
}

class _Report {
  const _Report({
    required this.words,
    required this.machine,
    required this.soon,
    required this.down,
  });

  final String words;
  final Machine? machine;
  final Priority soon;
  final bool down;
}

class _ReportForm extends StatefulWidget {
  const _ReportForm({
    required this.machines,
    required this.machine,
    required this.words,
  });

  /// To choose from, when it is not clear yet which one it is.
  final List<Machine> machines;
  final Machine? machine;
  final String words;

  @override
  State<_ReportForm> createState() => _ReportFormState();
}

class _ReportFormState extends State<_ReportForm> {
  static const _common = [
    'Strange noise',
    'Loose',
    'Worn out',
    'Does not start',
    'Dirty',
  ];

  late final _words = TextEditingController(text: widget.words);
  late Machine? _machine = widget.machine;
  Priority _soon = Priority.normal;
  bool _down = false;

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    Widget question(String text) =>
        Text(text, style: KType.label.tint(k.muted));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.machines.isNotEmpty) ...[
          question('Which one'),
          const V(2),
          Wrap(
            spacing: Gap.sm,
            children: [
              for (final m in widget.machines)
                KChip(
                  m.name,
                  selected: m.id == _machine?.id,
                  onTap: () => setState(() => _machine = m),
                ),
              KChip(
                'Something else',
                selected: _machine == null,
                onTap: () => setState(() {
                  _machine = null;
                  _down = false;
                }),
              ),
            ],
          ),
          const V(Gap.lg),
        ],
        KField(
          label: 'What you see',
          controller: _words,
          hint: 'Belt slips at low speed',
          maxLength: 80,
          textInputAction: TextInputAction.done,
          capitalization: TextCapitalization.sentences,
        ),
        if (widget.words.isEmpty) ...[
          const V(Gap.xs),
          ListenableBuilder(
            listenable: _words,
            builder: (context, _) => QuickWords(
              words: _common,
              picked: [_words.text],
              onTap: (w) => _words.text = _words.text == w ? '' : w,
            ),
          ),
        ],
        const V(Gap.lg),
        question('How soon'),
        const V(7),
        KSegmented(
          options: Priority.values.reversed.toList(),
          value: _soon,
          labelOf: (p) => p == Priority.low ? 'Later' : p.label,
          onChanged: (p) => setState(() => _soon = p),
        ),
        AnimatedSize(
          duration: Motion.base,
          curve: Motion.move,
          alignment: Alignment.topCenter,
          child: _machine == null
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: Gap.lg),
                  child: KGroup(
                    children: [
                      SettingRow(
                        title: 'Out of order',
                        subtitle: 'Nobody should use it until it is fixed',
                        control: KSwitch(
                          value: _down,
                          label: 'Out of order',
                          onChanged: (v) => setState(() {
                            _down = v;
                            if (v) _soon = Priority.urgent;
                          }),
                        ),
                      ),
                    ],
                  ),
                ),
        ),
        const V(Gap.xl),
        ListenableBuilder(
          listenable: _words,
          builder: (context, _) => KButton(
            'Put it on the list',
            expand: true,
            onPressed: _words.text.trim().isEmpty
                ? null
                : () => Navigator.pop(
                    context,
                    _Report(
                      words: _words.text.trim(),
                      machine: _machine,
                      soon: _soon,
                      down: _down,
                    ),
                  ),
          ),
        ),
      ],
    );
  }
}
