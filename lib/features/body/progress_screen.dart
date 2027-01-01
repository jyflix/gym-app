import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/new_day.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'progress_balance.dart';
import 'progress_body.dart';
import 'progress_strength.dart';
import 'progress_volume.dart';

enum ProgressView {
  strength('Strength'),
  volume('Volume'),
  balance('Balance'),
  body('Body');

  const ProgressView(this.label);

  final String label;
}

/// Progress from four sides, one at a time.
class ProgressScreen extends ConsumerStatefulWidget {
  const ProgressScreen({super.key, this.view = ProgressView.strength});

  final ProgressView view;

  @override
  ConsumerState<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends ConsumerState<ProgressScreen> with NewDay {
  late ProgressView _view = widget.view;

  /// Which way the next view comes in from.
  double _from = 0;

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(sessionProvider.select((s) => s.personId)) ?? '';
    return KScreen(
      title: 'Progress',
      children: [
        Bleed(
          child: _ViewSwitch(
            view: _view,
            onChanged: (v) => setState(() {
              _from = v.index > _view.index ? 40 : -40;
              _view = v;
            }),
          ),
        ),
        Bleed(
          child: SpringBuilder(
            key: ValueKey(_view),
            from: _from == 0 ? null : 0,
            to: 1,
            mass: Mass.kg15,
            builder: (context, v, child) => Opacity(
              opacity: (v * 1.5).clamp(0, 1),
              child: Transform.translate(
                offset: Offset(_from * (1 - v), 0),
                child: child,
              ),
            ),
            child: switch (_view) {
              ProgressView.strength => StrengthView(memberId: me),
              ProgressView.volume => VolumeView(memberId: me),
              ProgressView.balance => BalanceView(memberId: me),
              ProgressView.body => BodyView(memberId: me),
            },
          ),
        ),
      ],
    );
  }
}

/// Four views on one bar. When their names don't fit next to each other, they
/// become chips that scroll.
class _ViewSwitch extends StatelessWidget {
  const _ViewSwitch({required this.view, required this.onChanged});

  final ProgressView view;
  final ValueChanged<ProgressView> onChanged;

  @override
  Widget build(BuildContext context) {
    final gutter = KScreen.pagePadding(context);
    return LayoutBuilder(
      builder: (context, box) {
        final slot =
            (box.maxWidth - gutter.horizontal - 8) / ProgressView.values.length;
        final name = TextPainter(
          text: TextSpan(text: ProgressView.strength.label, style: KType.label),
          textDirection: TextDirection.ltr,
          textScaler: MediaQuery.textScalerOf(context),
        )..layout();
        final fits = name.width + 14 <= slot;
        name.dispose();
        if (!fits) {
          return ChipBar<ProgressView>(
            padding: gutter,
            options: ProgressView.values,
            value: view,
            labelOf: (v) => v.label,
            onChanged: onChanged,
          );
        }
        return Padding(
          padding: gutter,
          child: KSegmented<ProgressView>(
            options: ProgressView.values,
            value: view,
            labelOf: (v) => v.label,
            onChanged: onChanged,
          ),
        );
      },
    );
  }
}

/// The blocks of one view, spaced like the rest of the screen.
class ViewColumn extends StatelessWidget {
  const ViewColumn({super.key, required this.children});

  /// A [Bleed] runs to the edges.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: Gap.xl,
    children: [
      for (final c in children)
        c is Bleed
            ? c
            : Padding(padding: KScreen.pagePadding(context), child: c),
    ],
  );
}

/// What a view says, in one sentence above its picture.
class Finding extends StatelessWidget {
  const Finding(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: Motion.base,
    layoutBuilder: (child, old) =>
        Stack(alignment: Alignment.topLeft, children: [...old, ?child]),
    child: Text(
      text,
      key: ValueKey(text),
      style: KType.title.tint(context.k.ink),
    ),
  );
}
