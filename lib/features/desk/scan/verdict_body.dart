import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';
import '../member/door.dart';
import '../member/plan_words.dart';
import 'fix.dart';
import 'verdict.dart';

/// The answer of the gate in words: green and in, or the reason why not.
class VerdictBand extends StatelessWidget {
  const VerdictBand({super.key, required this.verdict, this.text});

  final Verdict verdict;

  /// Says something else than the reason.
  final String? text;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final tone = verdict.tone;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 13, 16, 13),
        decoration: BoxDecoration(
          color: tone.soft(k),
          borderRadius: BorderRadius.circular(Corner.control),
        ),
        child: Row(
          children: [
            Icon(
              switch (tone) {
                Tone.good => Ph.checkCircleFill,
                Tone.warn => Ph.warningCircleFill,
                _ => Ph.handPalmFill,
              },
              size: 24,
              color: tone.ink(k),
            ),
            const H(11),
            Expanded(
              child: Text(
                text ?? verdict.reason,
                style: KType.strong.tint(tone.ink(k)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The way past a gate that stays shut, or who can open it.
class FixButton extends ConsumerWidget {
  const FixButton({super.key, required this.verdict, required this.onFixed});

  final Verdict verdict;
  final ValueChanged<Fixed> onFixed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fix = verdict.fix;
    if (fix == null) return const SizedBox.shrink();
    if (!ref.watch(canProvider(fix.permission))) {
      return Text(
        'Your role can\'t do this: ${fix.permission.label.toLowerCase()}.',
        textAlign: TextAlign.center,
        style: KType.caption.tint(context.k.muted),
      );
    }
    return KButton(
      fixLabel(verdict),
      expand: true,
      haptic: Haptic.medium,
      onPressed: () async {
        final result = await applyFix(context, ref, verdict);
        if (context.mounted) onFixed(result);
      },
    );
  }
}

/// Lets [who] in when the gate agrees. Otherwise shows why not, with the button
/// that fixes it.
Future<void> checkInByHand(
  BuildContext context,
  WidgetRef ref,
  Person who,
) async {
  final verdict = judge(ref.read(gymProvider), who, now());
  if (verdict.opens) {
    letIn(context, ref, who);
    return;
  }
  final fixed = await showKSheet<Fixed>(
    context,
    builder: (sheet) => _ByHand(
      verdict: verdict,
      onFixed: (f) {
        if (f != Fixed.nothing && sheet.mounted) Navigator.pop(sheet, f);
      },
      onFile: () {
        Navigator.pop(sheet);
        context.push('/desk/member/${who.id}');
      },
    ),
  );
  if (!context.mounted) return;
  if (fixed == Fixed.letIn) {
    KToast.show(context, '${who.firstName} is in', icon: Ph.signInFill);
  }
  // Something else is in the way now, so say what.
  final gym = ref.read(gymProvider);
  final same = gym.person(who.id);
  if (fixed == Fixed.done && !judge(gym, same, now()).opens) {
    await checkInByHand(context, ref, same);
  }
}

class _ByHand extends ConsumerWidget {
  const _ByHand({
    required this.verdict,
    required this.onFixed,
    required this.onFile,
  });

  final Verdict verdict;
  final ValueChanged<Fixed> onFixed;
  final VoidCallback onFile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final who = verdict.person;
    if (who == null) return VerdictBand(verdict: verdict);
    final plan = ref.watch(gymProvider.select((g) => planWords(g, who)));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            LivingAvatar(look: who.look, size: 84, label: who.name),
            const H(Gap.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(who.name, style: KType.title.tint(k.ink)),
                  const V(3),
                  Text(plan.text, style: KType.body.tint(k.muted)),
                ],
              ),
            ),
          ],
        ),
        const V(Gap.lg),
        VerdictBand(verdict: verdict),
        const V(Gap.xl),
        FixButton(verdict: verdict, onFixed: onFixed),
        const V(Gap.sm),
        if (ref.watch(canProvider(Permission.viewMembers)))
          KButton(
            'Open their file',
            kind: KButtonKind.tonal,
            expand: true,
            onPressed: onFile,
          ),
      ],
    );
  }
}
