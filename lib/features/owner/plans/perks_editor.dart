import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';

/// The list of what comes with a plan. Type in a line to change it, pull it by
/// its handle to move it, or add one at the end.
class PerksEditor extends StatefulWidget {
  const PerksEditor({super.key, required this.perks, required this.onChanged});

  final List<String> perks;
  final ValueChanged<List<String>> onChanged;

  static const most = 8;

  @override
  State<PerksEditor> createState() => _PerksEditorState();
}

class _Perk {
  _Perk(String text) : text = TextEditingController(text: text);

  final TextEditingController text;
  final key = UniqueKey();
}

class _PerksEditorState extends State<PerksEditor> {
  late final List<_Perk> _perks = [for (final p in widget.perks) _Perk(p)];
  final _next = TextEditingController();
  final _nextFocus = FocusNode();

  @override
  void dispose() {
    for (final p in _perks) {
      p.text.dispose();
    }
    _next.dispose();
    _nextFocus.dispose();
    super.dispose();
  }

  void _report() => widget.onChanged([
    for (final p in _perks)
      if (p.text.text.trim() case final t when t.isNotEmpty) t,
  ]);

  void _move(int from, int to) {
    setState(() => _perks.insert(to, _perks.removeAt(from)));
    Haptics.fire(Haptic.medium);
    _report();
  }

  void _remove(_Perk perk) {
    setState(() => _perks.remove(perk));
    _report();
    // Its field is still on screen for this frame.
    WidgetsBinding.instance.addPostFrameCallback((_) => perk.text.dispose());
  }

  void _add() {
    final text = _next.text.trim();
    if (text.isEmpty) return;
    setState(() => _perks.add(_Perk(text)));
    _next.clear();
    _report();
    _nextFocus.requestFocus();
  }

  InputDecoration _plain(KPalette k, String hint) => InputDecoration(
    hintText: hint,
    filled: false,
    counterText: '',
    contentPadding: const EdgeInsets.symmetric(vertical: 13),
    border: InputBorder.none,
    enabledBorder: InputBorder.none,
    focusedBorder: InputBorder.none,
  );

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return ClipRRect(
      borderRadius: BorderRadius.circular(Corner.card),
      child: ColoredBox(
        color: k.surface,
        child: AnimatedSize(
          duration: Motion.base,
          curve: Motion.move,
          alignment: Alignment.topCenter,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ReorderableList(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _perks.length,
                onReorderItem: _move,
                proxyDecorator: (child, _, lift) => AnimatedBuilder(
                  animation: lift,
                  builder: (context, child) {
                    final v = Curves.easeOut.transform(lift.value);
                    return Transform.scale(
                      scale: 1 + .03 * v,
                      child: Material(
                        color: k.raised,
                        elevation: 10 * v,
                        shadowColor: Colors.black.withValues(alpha: .5),
                        borderRadius: BorderRadius.circular(Corner.control),
                        child: child,
                      ),
                    );
                  },
                  child: child,
                ),
                itemBuilder: (context, i) => _row(k, i),
              ),
              if (_perks.length < PerksEditor.most)
                Padding(
                  padding: const EdgeInsets.only(left: 52, right: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Semantics(
                          label: 'Add something they get',
                          child: TextField(
                            controller: _next,
                            focusNode: _nextFocus,
                            maxLength: 50,
                            textCapitalization: TextCapitalization.sentences,
                            textInputAction: TextInputAction.done,
                            scrollPadding: const EdgeInsets.fromLTRB(
                              20,
                              90,
                              20,
                              130,
                            ),
                            style: KType.body.tint(k.ink),
                            decoration: _plain(k, 'Add something'),
                            onChanged: (_) => setState(() {}),
                            onSubmitted: (_) => _add(),
                            onEditingComplete: () {},
                          ),
                        ),
                      ),
                      KIconButton(
                        Ph.plus,
                        label: 'Add it',
                        size: 44,
                        iconSize: 18,
                        background: Colors.transparent,
                        color: k.accentInk,
                        onPressed: _next.text.trim().isEmpty ? null : _add,
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(KPalette k, int i) {
    final perk = _perks[i];
    return Material(
      key: perk.key,
      type: MaterialType.transparency,
      child: Column(
        children: [
          Row(
            children: [
              ReorderableDragStartListener(
                index: i,
                child: Semantics(
                  label: 'Move ${perk.text.text}',
                  child: SizedBox(
                    width: 52,
                    height: 50,
                    child: Icon(Ph.dotsSixVertical, size: 20, color: k.faint),
                  ),
                ),
              ),
              Expanded(
                child: TextField(
                  controller: perk.text,
                  maxLines: null,
                  maxLength: 50,
                  keyboardType: TextInputType.text,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.done,
                  scrollPadding: const EdgeInsets.fromLTRB(20, 90, 20, 130),
                  inputFormatters: [
                    FilteringTextInputFormatter.singleLineFormatter,
                  ],
                  style: KType.body.tint(k.ink),
                  decoration: _plain(k, 'What they get'),
                  onChanged: (_) => _report(),
                ),
              ),
              KIconButton(
                Ph.x,
                label: 'Remove ${perk.text.text}',
                size: 44,
                iconSize: 16,
                background: Colors.transparent,
                color: k.muted,
                onPressed: () => _remove(perk),
              ),
              const H(4),
            ],
          ),
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 52),
            child: ColoredBox(
              color: k.line,
              child: const SizedBox(height: 1, width: double.infinity),
            ),
          ),
        ],
      ),
    );
  }
}
