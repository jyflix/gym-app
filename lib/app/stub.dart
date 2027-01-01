import 'package:material_ui/material_ui.dart';

import '../core/core.dart';

/// Stands in for a screen that is still being built.
class Stub extends StatelessWidget {
  const Stub(this.name, {super.key});

  final String name;

  @override
  Widget build(BuildContext context) => KScreen(
    title: name,
    children: const [
      EmptyState(title: 'Soon', body: 'This screen is being built.'),
    ],
  );
}
