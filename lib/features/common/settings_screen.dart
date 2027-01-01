import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'appearance_preview.dart';

/// Keep in step with `version` in pubspec.yaml. A test compares them.
const appVersion = '0.1.0';

/// Choices for this phone, and for the demo club.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trains = ref.watch(roleProvider.select((r) => r == Role.member));
    return KScreen(
      title: 'Settings',
      children: [
        const AppearancePicker(),
        const _Feel(),
        if (trains) const _Training(),
        const _DemoClub(),
        const _About(),
      ],
    );
  }
}

/// A quiet heading over one surface.
class _Part extends StatelessWidget {
  const _Part(this.title, {required this.children, this.below});

  final String title;
  final List<Widget> children;
  final Widget? below;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Semantics(
        header: true,
        child: Text(title, style: KType.label.tint(context.k.muted)),
      ),
      const V(10),
      KGroup(children: children),
      ?below,
    ],
  );
}

/// One yes-or-no choice.
class _Switch extends ConsumerWidget {
  const _Switch(
    this.title, {
    required this.detail,
    required this.on,
    required this.change,
    this.onChanged,
  });

  final String title;
  final String detail;
  final bool Function(Prefs p) on;
  final Prefs Function(Prefs p, bool on) change;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(prefsProvider.select(on));
    return SettingRow(
      title: title,
      subtitle: detail,
      control: KSwitch(
        value: value,
        label: title,
        onChanged: (v) {
          ref.read(prefsProvider.notifier).change((p) => change(p, v));
          onChanged?.call(v);
        },
      ),
    );
  }
}

class _Feel extends StatelessWidget {
  const _Feel();

  @override
  Widget build(BuildContext context) {
    final phone = View.of(context).platformDispatcher.accessibilityFeatures;
    return _Part(
      'Feel',
      children: [
        _Switch(
          'Haptics',
          detail: 'Small taps you can feel.',
          on: (p) => p.haptics,
          change: (p, v) => p.copyWith(haptics: v),
          // A first taste.
          onChanged: (v) => Haptics.fire(Haptic.heavy),
        ),
        _Switch(
          'Less motion',
          detail: phone.disableAnimations
              ? 'Your phone already asks for it.'
              : 'Things appear in place instead of moving.',
          on: (p) => p.lessMotion,
          change: (p, v) => p.copyWith(lessMotion: v),
        ),
      ],
    );
  }
}

class _Training extends StatelessWidget {
  const _Training();

  @override
  Widget build(BuildContext context) => _Part(
    'While you train',
    children: [
      _Switch(
        'Rest timer starts by itself',
        detail: 'Right after every set.',
        on: (p) => p.autoRest,
        change: (p, v) => p.copyWith(autoRest: v),
      ),
      _Switch(
        'Keep the screen on',
        detail: 'So you can see it from the bench.',
        on: (p) => p.keepAwake,
        change: (p, v) => p.copyWith(keepAwake: v),
      ),
    ],
  );
}

class _DemoClub extends ConsumerWidget {
  const _DemoClub();

  @override
  Widget build(BuildContext context, WidgetRef ref) => _Part(
    'Demo club',
    below: Padding(
      padding: const EdgeInsets.only(top: Gap.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HoldButton(
            'Hold to start over',
            icon: Ph.arrowCounterClockwise,
            danger: true,
            onDone: () => ref.read(gymProvider.notifier).resetDemo(),
          ),
          const V(Gap.sm),
          Text(
            'Puts the club back to day one and logs you out. Everything you did here is gone.',
            textAlign: TextAlign.center,
            style: KType.caption.tint(context.k.muted),
          ),
        ],
      ),
    ),
    children: [
      _Switch(
        'Live demo',
        detail: 'People come and go, and your messages get answers. All of it is made up, nobody real is writing.',
        on: (p) => p.liveClub,
        change: (p, v) => p.copyWith(liveClub: v),
      ),
    ],
  );
}

class _About extends ConsumerWidget {
  const _About();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    return _Part(
      'About',
      below: Padding(
        padding: const EdgeInsets.only(top: Gap.md),
        child: Text(
          'KNURL is a made-up club, and so is everyone in it.\nVersion $appVersion',
          textAlign: TextAlign.center,
          style: KType.caption.tint(k.muted),
        ),
      ),
      children: [
        KRow(
          title: 'Licences',
          subtitle: 'Open-source work this app is built on.',
          onTap: () => showLicensePage(
            context: context,
            applicationName: 'KNURL',
            applicationVersion: 'Version $appVersion',
            applicationLegalese: ref.read(gymProvider).info.tagline,
          ),
        ),
      ],
    );
  }
}
