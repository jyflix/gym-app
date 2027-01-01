import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import 'control_state.dart';

/// One line of the switchboard. Its key turns and lights up while something
/// waits for the owner, and new words push the old ones out.
class SwitchboardRow extends ConsumerWidget {
  const SwitchboardRow({super.key, required this.setting, required this.onTap});

  final Setting setting;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final state = ref.watch(settingProvider(setting));
    return Pressable(
      onTap: onTap,
      scale: .985,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 66),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              _Lamp(icon: setting.icon, lit: state.lit),
              const H(Gap.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(setting.title, style: KType.strong.tint(k.ink)),
                    const V(2),
                    _Words(state.words, lit: state.lit),
                  ],
                ),
              ),
              const H(Gap.sm),
              Icon(Ph.caretRight, size: 16, color: k.faint),
            ],
          ),
        ),
      ),
    );
  }
}

/// A round key. It turns to a stop when its lamp goes on or off.
class _Lamp extends StatelessWidget {
  const _Lamp({required this.icon, required this.lit});

  static const _size = 44.0;

  final IconData icon;
  final bool lit;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return SizedBox.square(
      dimension: _size,
      child: SpringBuilder(
        from: 0,
        to: lit ? 1 : 0,
        mass: Mass.kg15,
        delay: const Duration(milliseconds: 260),
        builder: (context, v, _) {
          final on = v.clamp(0.0, 1.0);
          return Stack(
            alignment: Alignment.center,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: k.sunken,
                  shape: BoxShape.circle,
                ),
                child: const SizedBox.square(dimension: _size),
              ),
              Transform.rotate(
                angle: (v - 1) * 1.6,
                child: Transform.scale(
                  scale: v.clamp(0.0, 1.2),
                  child: PlateDisc(
                    plate: k.plate,
                    size: _size,
                    detail: PlateDetail.simple,
                    child: const SizedBox.shrink(),
                  ),
                ),
              ),
              Icon(icon, size: 20, color: Color.lerp(k.ink, k.onAccent, on)),
            ],
          );
        },
      ),
    );
  }
}

class _Words extends StatelessWidget {
  const _Words(this.text, {required this.lit});

  final String text;
  final bool lit;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final entering = ValueKey('$text $lit');
    return ClipRect(
      child: AnimatedSwitcher(
        duration: Motion.slow,
        switchInCurve: Motion.enter,
        switchOutCurve: Motion.exit,
        transitionBuilder: (child, t) => SlideTransition(
          position: Tween(
            begin: Offset(0, child.key == entering ? .9 : -.9),
            end: Offset.zero,
          ).animate(t),
          child: FadeTransition(opacity: t, child: child),
        ),
        layoutBuilder: (child, old) =>
            Stack(alignment: Alignment.centerLeft, children: [...old, ?child]),
        child: Text(
          text,
          key: entering,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: KType.caption.size(14).tint(lit ? k.accentInk : k.muted),
        ),
      ),
    );
  }
}
