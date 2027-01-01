import 'package:material_ui/material_ui.dart';

import '../../../app/role_style.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';

/// The notification the way it will look, in the colours of the first role that
/// gets it. Fills up while you write.
class NoticePreview extends StatelessWidget {
  const NoticePreview({
    super.key,
    required this.title,
    required this.body,
    required this.pinned,
    required this.role,
  });

  final String title;
  final String body;
  final bool pinned;
  final Role role;

  static final _themes = <(Plate, Brightness), ThemeData>{};

  @override
  Widget build(BuildContext context) {
    final brightness = context.k.brightness;
    final theme = _themes[(role.plate, brightness)] ??= buildKTheme(
      role.plate,
      brightness,
    );
    final empty = title.trim().isEmpty && body.trim().isEmpty;
    return Semantics(
      container: true,
      label: empty
          ? 'Preview. Nothing written yet'
          : 'Preview: ${title.trim()}. ${body.trim()}',
      excludeSemantics: true,
      child: Theme(
        data: theme,
        child: Builder(
          builder: (context) {
            final k = context.k;
            return Container(
              padding: const EdgeInsets.fromLTRB(14, 14, 16, 15),
              decoration: BoxDecoration(
                color: k.isDark ? k.raised : k.surface,
                borderRadius: BorderRadius.circular(Corner.card),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Mark(pinned: pinned),
                  const H(Gap.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                title.trim().isEmpty
                                    ? 'Your headline'
                                    : title.trim(),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: KType.strong.tint(
                                  title.trim().isEmpty ? k.faint : k.ink,
                                ),
                              ),
                            ),
                            const H(Gap.md),
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                'now',
                                style: KType.caption.tint(k.muted),
                              ),
                            ),
                          ],
                        ),
                        const V(2),
                        AnimatedSize(
                          duration: Motion.base,
                          curve: Motion.move,
                          alignment: Alignment.topLeft,
                          child: SizedBox(
                            width: double.infinity,
                            child: Text(
                              body.trim().isEmpty
                                  ? 'What people need to know.'
                                  : body.trim(),
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: KType.caption
                                  .size(14)
                                  .tint(
                                    body.trim().isEmpty ? k.faint : k.muted,
                                  ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// A megaphone, or a pin that is pushed in when the message stays on top.
class _Mark extends StatelessWidget {
  const _Mark({required this.pinned});

  final bool pinned;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(color: k.accentSoft, shape: BoxShape.circle),
      child: AnimatedSwitcher(
        duration: Motion.slow,
        switchInCurve: Curves.easeOutBack,
        switchOutCurve: Motion.exit,
        transitionBuilder: (child, a) => ScaleTransition(
          scale: Tween(begin: 1.9, end: 1.0).animate(a),
          child: FadeTransition(opacity: a, child: child),
        ),
        child: Icon(
          pinned ? Ph.pushPinFill : Ph.megaphoneFill,
          key: ValueKey(pinned),
          size: 20,
          color: k.accentInk,
        ),
      ),
    );
  }
}
