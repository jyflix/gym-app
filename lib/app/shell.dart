import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/core.dart';
import '../data/data.dart';
import 'role_style.dart';

/// Frame around a role's tabs, with the rolling tab bar.
class RoleShell extends ConsumerStatefulWidget {
  const RoleShell({super.key, required this.role, required this.shell});

  final Role role;
  final StatefulNavigationShell shell;

  @override
  ConsumerState<RoleShell> createState() => _RoleShellState();
}

class _RoleShellState extends ConsumerState<RoleShell> {
  final _ping = ValueNotifier(0);

  @override
  void dispose() {
    _ping.dispose();
    super.dispose();
  }

  void _tap(int i) {
    if (i == widget.shell.currentIndex) {
      _ping.value++;
      return;
    }
    widget.shell.goBranch(i);
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(sessionProvider.select((s) => s.personId)) ?? '';
    return TabPing(
      ping: _ping,
      child: Scaffold(
        extendBody: true,
        body: widget.shell,
        bottomNavigationBar: RollingNavBar(
          index: widget.shell.currentIndex,
          onTap: _tap,
          items: [
            for (final (route, item) in widget.role.tabs)
              NavItem(
                item.label,
                item.icon,
                item.activeIcon,
                // A number each, so the bar only builds when one changes.
                badge: ref.watch(
                  gymProvider.select((g) => _waiting(g, me, route)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// How much is waiting behind a tab.
int _waiting(GymState g, String me, String route) => switch (route) {
  '/trainer/inbox' || '/nutrition/inbox' => g.unreadMessages(me),
  '/trainer/today' || '/nutrition/today' =>
    g
        .appointmentsOf(me)
        .where((a) => a.status == AppointmentStatus.requested)
        .length,
  '/desk/leads' => g.leadsIn(LeadStage.fresh).length,
  '/tech/jobs' => g.tickets.where((t) => t.status == TicketStatus.open).length,
  _ => 0,
};

/// Keeps every tab alive and slides between them in the direction the plate
/// rolls.
class TabStage extends StatefulWidget {
  const TabStage({super.key, required this.index, required this.children});

  final int index;
  final List<Widget> children;

  @override
  State<TabStage> createState() => _TabStageState();
}

class _TabStageState extends State<TabStage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _in = AnimationController.unbounded(
    vsync: this,
    value: 1,
  );
  double _from = 0;

  @override
  void didUpdateWidget(TabStage old) {
    super.didUpdateWidget(old);
    if (old.index == widget.index) return;
    _from = widget.index > old.index ? 34 : -34;
    if (Motion.reduced(context)) {
      _in.value = 1;
    } else {
      _in.value = 0;
      _in.springTo(1, mass: Mass.kg15);
    }
  }

  @override
  void dispose() {
    _in.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      for (final (i, child) in widget.children.indexed)
        Offstage(
          offstage: i != widget.index,
          child: TickerMode(
            enabled: i == widget.index,
            // Hidden tabs must not take part in Hero flights: they often show
            // the same portrait. The same structure for every tab, so none of them loses state.
            child: HeroMode(
              enabled: i == widget.index,
              child: AnimatedBuilder(
                animation: _in,
                builder: (context, child) {
                  final v = i == widget.index ? _in.value : 1.0;
                  return Opacity(
                    opacity: (.25 + v * 1.2).clamp(0, 1),
                    child: Transform.translate(
                      offset: Offset(_from * (1 - v), 0),
                      child: child,
                    ),
                  );
                },
                child: child,
              ),
            ),
          ),
        ),
    ],
  );
}
