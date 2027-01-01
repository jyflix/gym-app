import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import 'chat_flight.dart';
import 'on_floor.dart';

/// Where you write. A plate rolls in as soon as there is something to send, and
/// short answers wait above the field until you start typing.
class ChatComposer extends StatefulWidget {
  const ChatComposer({
    super.key,
    required this.hint,
    required this.lines,
    required this.draft,
    required this.replies,
    required this.onDraft,
    required this.onSend,
  });

  final String hint;

  /// How many lines the field grows to before it scrolls.
  final int lines;

  /// What is in the field at the start.
  final String draft;

  /// Answers that go out with one tap.
  final List<String> replies;

  /// Called with every change of the words in the field.
  final ValueChanged<String> onDraft;

  /// Gets the words and the place they leave from.
  final void Function(String text, Launch? from) onSend;

  @override
  State<ChatComposer> createState() => _ChatComposerState();
}

class _ChatComposerState extends State<ChatComposer> {
  static const _radius = 24.0;
  static const _inset = Offset(18, 12);

  late final _text = TextEditingController(text: widget.draft);
  final _focus = FocusNode();
  final _field = GlobalKey();
  late bool _ready = widget.draft.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    _text.addListener(_look);
    _focus.addListener(_look);
  }

  void _look() {
    widget.onDraft(_text.text);
    final ready = _text.text.trim().isNotEmpty;
    if (ready != _ready || !ready) setState(() => _ready = ready);
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _send() {
    final words = _text.text.trim();
    if (words.isEmpty) return;
    final k = context.k;
    final from = Launch.of(
      _field,
      color: k.sunken,
      radius: _radius,
      inset: _inset,
      ink: k.ink,
      textSize: 16,
    );
    _text.clear();
    widget.onSend(words, from);
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final gutter = KScreen.pagePadding(context);
    final safe = MediaQuery.paddingOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: math.max(safe, 12)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Replies(
            replies: widget.replies,
            show: !_focus.hasFocus && !_ready,
            gutter: gutter,
            onSend: widget.onSend,
          ),
          Padding(
            padding: gutter,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Container(
                    key: _field,
                    constraints: const BoxConstraints(minHeight: 48),
                    alignment: Alignment.centerLeft,
                    decoration: BoxDecoration(
                      color: k.sunken,
                      borderRadius: BorderRadius.circular(_radius),
                    ),
                    child: TextField(
                      controller: _text,
                      focusNode: _focus,
                      minLines: 1,
                      maxLines: widget.lines,
                      keyboardType: TextInputType.text,
                      textInputAction: TextInputAction.send,
                      textCapitalization: TextCapitalization.sentences,
                      style: KType.body.size(16).tint(k.ink),
                      // Keeps the keyboard up after sending.
                      onEditingComplete: () {},
                      onSubmitted: (_) => _send(),
                      decoration: InputDecoration(
                        hintText: widget.hint,
                        hintMaxLines: 1,
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: _inset.dx,
                          vertical: _inset.dy,
                        ),
                      ),
                    ),
                  ),
                ),
                _SendPlate(ready: _ready, onTap: _send),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Rolls in from the edge of the screen and makes the field give way.
class _SendPlate extends StatelessWidget {
  const _SendPlate({required this.ready, required this.onTap});

  final bool ready;
  final VoidCallback onTap;

  static const _size = 48.0;
  static const _way = 76.0;

  @override
  Widget build(BuildContext context) {
    final plate = context.k.plateOnPage;
    return SpringBuilder(
      to: ready ? 1 : 0,
      mass: Mass.kg5,
      builder: (context, v, _) => SizedBox(
        width: (_size + Gap.sm) * math.max(0, v),
        height: _size,
        child: v <= .01
            ? null
            : OverflowBox(
                alignment: Alignment.centerLeft,
                maxWidth: double.infinity,
                child: Transform.translate(
                  offset: Offset(Gap.sm + (_way - _size) * (1 - v), 0),
                  child: Pressable(
                    onTap: ready ? onTap : null,
                    label: 'Send',
                    scale: .88,
                    radius: _size / 2,
                    child: PlateDisc(
                      plate: plate,
                      size: _size,
                      detail: PlateDetail.simple,
                      turn: _way * (1 - v) / (math.pi * _size),
                      child: Icon(Ph.arrowUp, size: 21, color: plate.onFill),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

class _Replies extends StatelessWidget {
  const _Replies({
    required this.replies,
    required this.show,
    required this.gutter,
    required this.onSend,
  });

  final List<String> replies;
  final bool show;
  final EdgeInsets gutter;
  final void Function(String text, Launch? from) onSend;

  @override
  Widget build(BuildContext context) => SpringBuilder(
    to: show && replies.isNotEmpty ? 1 : 0,
    mass: Mass.kg5,
    builder: (context, v, child) => v <= 0
        ? const SizedBox(width: double.infinity)
        : ClipRect(
            child: Align(
              alignment: Alignment.topCenter,
              heightFactor: math.max(0, v),
              child: Opacity(opacity: v.clamp(0, 1), child: child),
            ),
          ),
    child: SizedBox(
      width: double.infinity,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: gutter.copyWith(top: 2, bottom: 8),
        child: Row(
          spacing: Gap.sm,
          children: [
            for (final r in replies)
              _Reply(r, key: ValueKey(r), onSend: onSend),
          ],
        ),
      ),
    ),
  );
}

/// An answer that is ready to go. It flies up and turns into your bubble.
class _Reply extends StatefulWidget {
  const _Reply(this.text, {super.key, required this.onSend});

  final String text;
  final void Function(String text, Launch? from) onSend;

  @override
  State<_Reply> createState() => _ReplyState();
}

class _ReplyState extends State<_Reply> {
  static const _inset = Offset(15, 11);
  static const _textSize = 14.5;

  final _box = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Pressable(
      onTap: () => widget.onSend(
        widget.text,
        Launch.of(
          _box,
          color: k.accentSoft,
          radius: 22,
          inset: _inset,
          ink: k.accentInk,
          textSize: _textSize,
        ),
      ),
      scale: .94,
      radius: 22,
      child: Container(
        key: _box,
        constraints: const BoxConstraints(minHeight: 44),
        padding: EdgeInsets.symmetric(
          horizontal: _inset.dx,
          vertical: _inset.dy,
        ),
        decoration: BoxDecoration(
          color: k.accentSoft,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Text(
          widget.text,
          style: KType.strong.size(_textSize).tint(k.accentInk),
        ),
      ),
    );
  }
}
