import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../haptics.dart';
import '../icons.dart';
import '../motion/springs.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../theme/type.dart';
import 'tone.dart';

/// A short message that drops in from the top and leaves by itself. Say what
/// happened, in the past tense: "Booked", "Payment taken".
abstract final class KToast {
  static OverlayEntry? _entry;

  static void show(
    BuildContext context,
    String text, {
    IconData? icon,
    Tone tone = Tone.good,
    String? action,
    VoidCallback? onAction,
    Duration stay = const Duration(milliseconds: 2800),
  }) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;
    dismiss();
    Haptics.fire(tone == Tone.bad ? Haptic.heavy : Haptic.light);
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _Toast(
        text: text,
        icon:
            icon ??
            switch (tone) {
              Tone.bad => Ph.warningFill,
              Tone.warn => Ph.warningCircleFill,
              _ => Ph.checkCircleFill,
            },
        tone: tone,
        action: action,
        onAction: onAction,
        stay: stay,
        onGone: () {
          if (_entry == entry) _entry = null;
          if (entry.mounted) entry.remove();
        },
      ),
    );
    _entry = entry;
    overlay.insert(entry);
  }

  static void dismiss() {
    final entry = _entry;
    _entry = null;
    if (entry != null && entry.mounted) entry.remove();
  }
}

class _Toast extends StatefulWidget {
  const _Toast({
    required this.text,
    required this.icon,
    required this.tone,
    required this.action,
    required this.onAction,
    required this.stay,
    required this.onGone,
  });

  final String text;
  final IconData icon;
  final Tone tone;
  final String? action;
  final VoidCallback? onAction;
  final Duration stay;
  final VoidCallback onGone;

  @override
  State<_Toast> createState() => _ToastState();
}

class _ToastState extends State<_Toast> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );
  Timer? _timer;
  double _drag = 0;
  bool _started = false;
  bool _leaving = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    Motion.reduced(context) ? _c.value = 1 : _c.springTo(1, mass: Mass.kg5);
    // Getting to the button takes longer with a screen reader, and it is often
    // the only way back.
    final slow =
        widget.action != null && MediaQuery.accessibleNavigationOf(context);
    _timer = Timer(slow ? const Duration(seconds: 30) : widget.stay, _leave);
  }

  Future<void> _leave() async {
    _timer?.cancel();
    if (!mounted || _leaving) return;
    setState(() => _leaving = true);
    await _c.animateTo(0, duration: Motion.base, curve: Motion.exit);
    if (mounted) widget.onGone();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final top = MediaQuery.paddingOf(context).top + 8;
    return Positioned(
      top: top,
      left: Gap.lg,
      right: Gap.lg,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, child) => Transform.translate(
          offset: Offset(0, -(top + 90) * (1 - _c.value) + _drag),
          child: child,
        ),
        child: Align(
          alignment: Alignment.topCenter,
          child: IgnorePointer(
            ignoring: _leaving,
            child: GestureDetector(
              onVerticalDragUpdate: (d) => setState(
                () => _drag = (_drag + d.delta.dy).clamp(-120, 12).toDouble(),
              ),
              onVerticalDragEnd: (_) =>
                  _drag < -18 ? _leave() : setState(() => _drag = 0),
              child: Semantics(
                container: true,
                liveRegion: true,
                onDismiss: _leave,
                child: Material(
                  color: k.floorRaised,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: BorderSide(color: k.onFloor.withValues(alpha: .1)),
                  ),
                  elevation: 10,
                  shadowColor: Colors.black.withValues(alpha: .4),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 6, 10, 6),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 42),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            widget.icon,
                            size: 22,
                            color: switch (widget.tone) {
                              Tone.bad => const Color(0xFFFF7F76),
                              Tone.warn => const Color(0xFFFFC845),
                              Tone.good => const Color(0xFF4CC98B),
                              _ => k.onFloor,
                            },
                          ),
                          const H(10),
                          Flexible(
                            child: Text(
                              widget.text,
                              style: KType.strong.size(14.5).tint(k.onFloor),
                            ),
                          ),
                          if (widget.action != null)
                            TextButton(
                              onPressed: () {
                                if (_leaving) return;
                                widget.onAction?.call();
                                _leave();
                              },
                              style: TextButton.styleFrom(
                                foregroundColor: k.floorAccent,
                              ),
                              child: Text(widget.action!),
                            )
                          else
                            const H(6),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
