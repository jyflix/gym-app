import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../control/parts.dart';
import 'audit_row.dart';
import 'audit_words.dart';
import 'people_filter.dart';

/// Who did what in the club, newest first.
class AuditScreen extends ConsumerStatefulWidget {
  const AuditScreen({super.key});

  @override
  ConsumerState<AuditScreen> createState() => _AuditScreenState();
}

class _AuditScreenState extends ConsumerState<AuditScreen> {
  final _search = TextEditingController();
  String _words = '';
  AuditKind? _kind;
  String? _by;

  /// What was there when the screen opened. Anything else slides in.
  late final Set<String> _old = {
    for (final e in ref.read(gymProvider).audit) e.id,
  };

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// What is new has been seen once the filters change, so it does not slide in
  /// again.
  void _filter(VoidCallback change) => setState(() {
    _old.addAll([for (final e in ref.read(gymProvider).audit) e.id]);
    change();
  });

  void _clear() {
    _search.clear();
    _filter(() {
      _words = '';
      _kind = null;
      _by = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(canProvider(Permission.viewAudit))) {
      return const KScreen(
        title: 'Activity',
        children: [OwnerMay(Permission.viewAudit, child: SizedBox.shrink())],
      );
    }
    final audit = ref.watch(gymProvider.select((g) => g.audit));
    final people = ref.watch(gymProvider.select((g) => g.people));
    final g = ref.read(gymProvider);
    if (audit.isEmpty) {
      return KScreen(
        title: 'Activity',
        children: [
          EmptyState(
            title: 'Nothing yet',
            body: 'As soon as someone on the team changes something, it shows up here with their name.',
            action: 'See your team',
            onAction: () => openRoute(context, ref, '/owner/people'),
          ),
        ],
      );
    }

    final busy = <String, int>{};
    for (final e in audit) {
      busy.update(e.by, (n) => n + 1, ifAbsent: () => 1);
    }
    final who = {for (final p in people) p.id: p};
    final team = [for (final id in busy.keys) who[id] ?? g.person(id)]
      ..sort((a, b) => (busy[b.id] ?? 0).compareTo(busy[a.id] ?? 0));
    final kinds = {for (final e in audit) e.kind, ?_kind};
    final found = findEntries(g, kind: _kind, by: _by, words: _words);
    final gutter = KScreen.pagePadding(context);

    return KScreen(
      title: 'Activity',
      subtitle: 'What the team changed, newest first',
      gap: Gap.lg,
      slivers: [
        if (found.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: gutter.copyWith(top: Gap.xl),
              child: EmptyState(
                title: 'Nothing fits',
                body: _words.trim().isEmpty
                    ? 'There is no entry for this choice.'
                    : 'There is no entry for "${_words.trim()}".',
                action: 'Show everything',
                onAction: _clear,
              ),
            ),
          )
        else
          SliverPadding(
            padding: gutter.copyWith(top: Gap.sm),
            sliver: SliverList.builder(
              itemCount: found.length + 1,
              // A new entry on top must not rebuild the ones below from scratch.
              findChildIndexCallback: (key) {
                final i = found.indexWhere((e) => ValueKey(e.id) == key);
                return i < 0 ? null : i;
              },
              itemBuilder: (context, i) {
                if (i == found.length) return _End(all: found.length == 400);
                final e = found[i];
                final first = i == 0 || !sameDay(found[i - 1].at, e.at);
                final last =
                    i == found.length - 1 || !sameDay(found[i + 1].at, e.at);
                return Column(
                  key: ValueKey(e.id),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (first) _Day(e.at, top: i > 0),
                    AuditRow(
                      key: ValueKey('row ${e.id}'),
                      entry: e,
                      who: who[e.by] ?? g.person(e.by),
                      first: first,
                      last: last,
                      fresh: !_old.contains(e.id),
                    ),
                  ],
                );
              },
            ),
          ),
      ],
      children: [
        KSearchField(
          controller: _search,
          hint: 'Search the log',
          onChanged: (v) => _filter(() => _words = v),
        ),
        Bleed(
          child: ChipBar<AuditKind?>(
            padding: gutter.copyWith(right: Gap.page),
            options: [
              null,
              for (final kind in AuditKind.values)
                if (kinds.contains(kind)) kind,
            ],
            value: _kind,
            labelOf: (kind) => kind?.label ?? 'Everything',
            iconOf: (kind) => kind?.icon,
            onChanged: (kind) => _filter(() => _kind = kind),
          ),
        ),
        if (team.length > 1)
          Bleed(
            child: PeopleFilter(
              people: team,
              value: _by,
              onChanged: (id) => _filter(() => _by = id),
            ),
          ),
      ],
    );
  }
}

class _Day extends StatelessWidget {
  const _Day(this.at, {required this.top});

  final DateTime at;
  final bool top;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: top ? Gap.xl : Gap.md, bottom: 6),
    child: Semantics(
      header: true,
      child: Text(Fmt.day(at), style: KType.title.tint(context.k.ink)),
    ),
  );
}

/// Where the log ends.
class _End extends StatelessWidget {
  const _End({required this.all});

  final bool all;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: Gap.xl),
    child: Text(
      all ? 'The log keeps the last 400 entries.' : 'That is everything.',
      textAlign: TextAlign.center,
      style: KType.caption.tint(context.k.muted),
    ),
  );
}
