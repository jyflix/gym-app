import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';

/// Shows [child] while the owner may do [permission]. Owners can switch things
/// off for themselves, so what is missing says where to get it back.
class OwnerMay extends ConsumerWidget {
  const OwnerMay(this.permission, {super.key, required this.child});

  final Permission permission;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(canProvider(permission))) return child;
    return EmptyState(
      title: 'Switched off for owners',
      body:
          '"${permission.label}" is off for your role. You can switch it on again yourself.',
      picture: const IconWell(Ph.lockKeyFill, size: 72),
      action: 'Who can do what',
      onAction: () => context.push('/owner/access'),
    );
  }
}

/// What a change does and to whom, in words. Sits right under the control that
/// causes it. Comes and goes by itself when [text] turns null.
class Effect extends StatelessWidget {
  const Effect(
    this.text, {
    super.key,
    this.tone = Tone.neutral,
    this.padding = const EdgeInsets.only(top: Gap.md),
  });

  final String? text;
  final Tone tone;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final text = this.text;
    return AnimatedSize(
      duration: Motion.base,
      curve: Motion.move,
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: Motion.base,
        layoutBuilder: (child, old) => Stack(
          children: [
            for (final o in old) Positioned(left: 0, right: 0, child: o),
            ?child,
          ],
        ),
        child: text == null
            ? const SizedBox(width: double.infinity)
            : Semantics(
                key: ValueKey('$text $tone'),
                liveRegion: true,
                child: Padding(
                  padding: padding,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 1.5),
                        child: Icon(
                          switch (tone) {
                            Tone.warn || Tone.bad => Ph.warningFill,
                            _ => Ph.infoFill,
                          },
                          size: 16,
                          color: tone == Tone.neutral ? k.faint : tone.ink(k),
                        ),
                      ),
                      const H(Gap.sm),
                      Expanded(
                        child: Text(
                          text,
                          style: KType.caption.size(13.5).tint(tone.ink(k)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}

/// One line of big type that shrinks when it is too wide. It keeps its [height],
/// so nothing below it moves when a number gets longer.
class FitLine extends StatelessWidget {
  const FitLine({
    super.key,
    required this.height,
    required this.child,
    this.alignment = Alignment.center,
  });

  /// At a text size of 100%.
  final double height;
  final Alignment alignment;
  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: MediaQuery.textScalerOf(context).scale(height).ceilToDouble(),
    child: FittedBox(fit: BoxFit.scaleDown, alignment: alignment, child: child),
  );
}

/// The steel that plates stand on, lit from above.
class SteelRail extends StatelessWidget {
  const SteelRail({super.key, this.height = 8});

  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    width: double.infinity,
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: steelShades,
        ),
      ),
    ),
  );
}

/// Steel from its bright edge to its shadow.
final List<Color> steelShades = [
  Color.lerp(Plate.steel.fill, Colors.white, .68) ?? Plate.steel.fill,
  Plate.steel.fill,
  Color.lerp(Plate.steel.fill, Colors.black, .42) ?? Plate.steel.fill,
];
