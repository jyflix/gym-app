import 'package:material_ui/material_ui.dart';

import '../../app/stub.dart';

/// Everything the club knows about one member, with the actions staff need. Used
/// by the front desk and the owner.
class MemberFile extends StatelessWidget {
  const MemberFile({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context) => const Stub('Member');
}
