import 'package:material_ui/material_ui.dart';

import '../haptics.dart';
import '../motion/reveal.dart';
import '../theme/palette.dart';
import '../theme/phone_bars.dart';
import '../theme/tokens.dart';
import '../theme/type.dart';
import 'buttons.dart';

/// Opens a bottom sheet that fits its content, scrolls when it must and stays
/// above the keyboard.
Future<T?> showKSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  String? title,
  String? subtitle,

  /// Stays at the bottom while the content scrolls.
  WidgetBuilder? footer,
  bool dismissible = true,
}) {
  Haptics.fire(Haptic.light);
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    isDismissible: dismissible,
    enableDrag: dismissible,
    barrierColor: Colors.black.withValues(alpha: .5),
    sheetAnimationStyle: const AnimationStyle(
      duration: Duration(milliseconds: 460),
      reverseDuration: Duration(milliseconds: 240),
      curve: Cubic(.16, 1.06, .3, 1),
      reverseCurve: Curves.easeInCubic,
    ),
    builder: (context) => KSheet(
      title: title,
      subtitle: subtitle,
      footer: footer?.call(context),
      child: Builder(builder: builder),
    ),
  );
}

/// The body of a bottom sheet.
class KSheet extends StatelessWidget {
  const KSheet({
    super.key,
    required this.child,
    this.title,
    this.subtitle,
    this.footer,
  });

  final Widget child;
  final String? title;
  final String? subtitle;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final media = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: (media.size.height - media.viewInsets.bottom) * .92,
          maxWidth: 560,
        ),
        child: PhoneBars(
          // The sheet covers the home bar, and may be lighter than the page.
          darkBottom: k.isDark,
          child: Material(
            color: k.bg,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(Corner.sheet),
            ),
            clipBehavior: Clip.antiAlias,
            child: RevealScope(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const V(10),
                  Center(
                    child: Container(
                      width: 44,
                      height: 5,
                      decoration: BoxDecoration(
                        color: k.line,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                  if (title != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        Gap.page,
                        18,
                        Gap.page,
                        0,
                      ),
                      child: Semantics(
                        header: true,
                        child: Text(title!, style: KType.title.tint(k.ink)),
                      ),
                    ),
                  if (subtitle != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        Gap.page,
                        5,
                        Gap.page,
                        0,
                      ),
                      child: Text(subtitle!, style: KType.body.tint(k.muted)),
                    ),
                  Flexible(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(
                        Gap.page,
                        18,
                        Gap.page,
                        footer == null ? 20 + media.padding.bottom : 12,
                      ),
                      child: child,
                    ),
                  ),
                  if (footer != null)
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        Gap.page,
                        8,
                        Gap.page,
                        16 + media.padding.bottom,
                      ),
                      child: footer,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Asks before doing something that can't be undone. Name the action in
/// [confirm], for example "Cancel booking", never "OK".
Future<bool> confirmSheet(
  BuildContext context, {
  required String title,
  required String body,
  required String confirm,
  String cancel = 'Keep it',
  bool destructive = true,
}) async {
  final yes = await showKSheet<bool>(
    context,
    title: title,
    builder: (context) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(body, style: KType.body.tint(context.k.muted)),
        const V(Gap.xl),
        KButton(
          confirm,
          kind: destructive ? KButtonKind.danger : KButtonKind.filled,
          expand: true,
          haptic: Haptic.medium,
          onPressed: () => Navigator.pop(context, true),
        ),
        const V(Gap.sm),
        KButton(
          cancel,
          kind: KButtonKind.tonal,
          expand: true,
          onPressed: () => Navigator.pop(context, false),
        ),
      ],
    ),
  );
  return yes ?? false;
}
