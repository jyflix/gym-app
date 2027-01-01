import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../control/parts.dart';
import 'audience.dart';
import 'delivery_stage.dart';
import 'sent_list.dart';

/// Write something to people in the club. You see it the way they will.
class AnnounceScreen extends ConsumerStatefulWidget {
  const AnnounceScreen({super.key});

  @override
  ConsumerState<AnnounceScreen> createState() => _AnnounceScreenState();
}

class _AnnounceScreenState extends ConsumerState<AnnounceScreen> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  final _scroll = ScrollController();
  final _stage = GlobalKey<DeliveryStageState>();
  Set<Role> _to = {Role.member};
  bool _pinned = false;
  bool _sending = false;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _toggle(Role role) => setState(
    () => _to = _to.contains(role) ? ({..._to}..remove(role)) : {..._to, role},
  );

  Future<bool> _send(List<Role> to, int people) async {
    final pinned = _pinned && to.contains(Role.member);
    if (_sending) return false;
    final title = _title.text;
    final body = _body.text;
    final sent = attempt(
      context,
      () => ref
          .read(gymProvider.notifier)
          .announce(title: title, body: body, audience: to, pinned: pinned),
    );
    if (!sent) return false;
    setState(() => _sending = true);
    FocusScope.of(context).unfocus();
    if (_scroll.hasClients && _scroll.offset > 0) {
      await _scroll.animateTo(0, duration: Motion.base, curve: Motion.move);
    }
    await _stage.currentState?.deliver();
    if (!mounted) return true;
    _title.clear();
    _body.clear();
    setState(() {
      _sending = false;
      _pinned = false;
    });
    KToast.show(
      context,
      '${Fmt.count(people, 'person has', 'people have')} it now',
      icon: Ph.paperPlaneTiltFill,
    );
    return true;
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(gymProvider.select((g) => g.people));
    final me = ref.watch(sessionProvider.select((s) => s.personId));
    final may = ref.watch(canProvider(Permission.announce));
    if (!may) {
      return const KScreen(
        title: 'Announcements',
        children: [OwnerMay(Permission.announce, child: SizedBox.shrink())],
      );
    }
    final reach = reachable(ref.read(gymProvider), sender: me);
    final to = [
      for (final r in reach.keys)
        if (_to.contains(r)) r,
    ];
    // Only members have news to stay on top of.
    final news = to.contains(Role.member);
    final people = to.fold(0, (sum, r) => sum + (reach[r] ?? 0));
    final all = to.length == reach.length;
    return KScreen(
      title: 'Announcements',
      controller: _scroll,
      hero: Padding(
        padding: const EdgeInsets.only(top: 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListenableBuilder(
              listenable: Listenable.merge([_title, _body]),
              builder: (context, _) => DeliveryStage(
                key: _stage,
                title: _title.text,
                body: _body.text,
                pinned: _pinned && news,
                roles: [...reach.keys],
                chosen: {...to},
                onTap: _toggle,
              ),
            ),
            const V(10),
            _Crowd(
              words: audienceWords(to, all: reach.keys),
              people: people,
              all: all,
              onAll: () => setState(() => _to = all ? {} : {...reach.keys}),
            ),
          ],
        ),
      ),
      bottom: SlideToAct(
        to.isEmpty
            ? 'Choose who gets it'
            : 'Send to ${Fmt.count(people, 'person', 'people')}',
        icon: Ph.paperPlaneTiltFill,
        onFloor: false,
        resetAfter: const Duration(milliseconds: 300),
        onDone: () => _send(to, people),
      ),
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            KField(
              label: 'Headline',
              controller: _title,
              hint: 'Sauna open until midnight',
              maxLength: 60,
              enabled: !_sending,
              capitalization: TextCapitalization.sentences,
            ),
            const V(Gap.lg),
            KField(
              label: 'Message',
              controller: _body,
              hint: 'What changes, from when, and what to do.',
              maxLines: 4,
              maxLength: 280,
              enabled: !_sending,
              capitalization: TextCapitalization.sentences,
            ),
            SmoothSize(
              duration: Motion.base,
              alignment: Alignment.topCenter,
              child: !news
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                      padding: const EdgeInsets.only(top: Gap.lg),
                      child: KGroup(
                        children: [
                          SettingRow(
                            title: 'Keep it on top',
                            subtitle: 'Stays first in the members\' news until you remove it.',
                            control: KSwitch(
                              value: _pinned,
                              label: 'Keep it on top',
                              onChanged: _sending
                                  ? null
                                  : (v) => setState(() => _pinned = v),
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
          ],
        ),
        const SentList(),
      ],
    );
  }
}

/// Who it goes to, in words, and everyone with one tap.
class _Crowd extends StatelessWidget {
  const _Crowd({
    required this.words,
    required this.people,
    required this.all,
    required this.onAll,
  });

  final String words;
  final int people;
  final bool all;
  final VoidCallback onAll;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Padding(
      padding: KScreen.pagePadding(context),
      child: Row(
        children: [
          Expanded(
            child: AnimatedSwitcher(
              duration: Motion.fast,
              layoutBuilder: (child, old) => Stack(
                alignment: Alignment.centerLeft,
                children: [...old, ?child],
              ),
              child: Text(
                people == 0
                    ? 'To nobody yet'
                    : 'To $words, ${Fmt.count(people, 'person', 'people')}',
                key: ValueKey('$words $people'),
                style: KType.body.tint(k.onFloor),
              ),
            ),
          ),
          const H(Gap.md),
          Pressable(
            onTap: onAll,
            scale: .94,
            radius: 10,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 2),
              child: Text(
                all ? 'Clear' : 'Everyone',
                style: KType.label.tint(k.floorAccent),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
