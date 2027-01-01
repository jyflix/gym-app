import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/core.dart';
import '../data/data.dart';
import 'role_style.dart';
import 'router.dart';

/// The app. Its colours follow the signed-in role.
class KnurlApp extends ConsumerWidget {
  const KnurlApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // A message and its way back belong to the person who got it.
    ref.listen(
      sessionProvider.select((s) => s.personId),
      (_, _) => KToast.dismiss(),
    );
    final plate = ref.watch(roleProvider).plate;
    // The new user's app is black and white, until they join.
    final colourless =
        ref.watch(meProvider.select((p) => p?.role)) == Role.guest;
    final appearance = ref.watch(prefsProvider.select((p) => p.appearance));
    return MaterialApp.router(
      title: 'KNURL',
      debugShowCheckedModeBanner: false,
      scrollBehavior: const _Hands(),
      routerConfig: ref.watch(routerProvider),
      theme: buildKTheme(plate, Brightness.light, colourless: colourless),
      darkTheme: buildKTheme(plate, Brightness.dark, colourless: colourless),
      themeMode: switch (appearance) {
        Appearance.system => ThemeMode.system,
        Appearance.light => ThemeMode.light,
        Appearance.dark => ThemeMode.dark,
      },
      builder: (context, child) => _Comfort(
        child: PlateWipe(child: ChalkLayer(child: child!)),
      ),
    );
  }
}

/// Lists move under a mouse as they do under a thumb, for tablets with a mouse
/// and for the preview in a browser.
class _Hands extends MaterialScrollBehavior {
  const _Hands();

  @override
  Set<PointerDeviceKind> get dragDevices => PointerDeviceKind.values.toSet();

  @override
  Widget buildScrollbar(_, Widget child, _) => child;
}

/// Applies comfort settings on top of what the phone asks for.
class _Comfort extends ConsumerWidget {
  const _Comfort({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final calm = ref.watch(prefsProvider.select((p) => p.lessMotion));
    final media = MediaQuery.of(context);
    return MediaQuery(
      data: media.copyWith(
        disableAnimations: media.disableAnimations || calm,
        textScaler: media.textScaler.clamp(maxScaleFactor: 1.5),
      ),
      child: child,
    );
  }
}
