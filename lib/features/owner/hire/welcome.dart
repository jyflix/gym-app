import 'dart:math' as math;

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../people/words.dart';
import '../staff/role_portrait.dart';

/// Someone new is on the team: their plate rolls in around them, and the club
/// claps.
class Welcome extends StatefulWidget {
  const Welcome({super.key, required this.person});

  final Person person;

  @override
  State<Welcome> createState() => _WelcomeState();
}

class _WelcomeState extends State<Welcome> {
  final _plate = GlobalKey();
  bool _clapped = false;

  void _clap() {
    final at = _plate.currentContext;
    if (_clapped || at == null) return;
    _clapped = true;
    ChalkLayer.clapFrom(at, power: 1.7);
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final p = widget.person;
    final width = MediaQuery.sizeOf(context).width;
    final size = math.min(226.0, width * .58);
    final contact = p.phone.isNotEmpty ? p.phone : p.email;
    return KScreen(
      title: 'Welcome, ${p.firstName}',
      subtitle: '${p.role.label} from today',
      hero: Padding(
        padding: const EdgeInsets.only(top: 26, bottom: 10),
        child: Center(
          child: RolePortrait(
            key: _plate,
            person: p,
            size: size,
            away: (width + size) / 2 + 12,
            onLanded: _clap,
          ),
        ),
      ),
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: Gap.sm,
        children: [
          KButton(
            'Open ${whose(p.firstName)} page',
            expand: true,
            onPressed: () => context.pushReplacement('/owner/staff/${p.id}'),
          ),
          KButton(
            'Say hello',
            kind: KButtonKind.tonal,
            expand: true,
            onPressed: () => context.pushReplacement('/chat/${p.id}'),
          ),
        ],
      ),
      children: [
        Text(
          '${p.firstName} can log in with $contact right away.',
          textAlign: TextAlign.center,
          style: KType.body.tint(k.ink),
        ),
      ],
    );
  }
}
