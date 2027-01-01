import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';

/// Lets someone pick an exercise from the library. Returns null when closed.
///
/// [like] puts exercises for the same muscles first, for swapping one out.
Future<Exercise?> pickExercise(BuildContext context, {Exercise? like}) =>
    showKSheet<Exercise>(
      context,
      title: like == null ? 'Add an exercise' : 'Swap ${like.name}',
      builder: (context) => Column(
        children: [
          for (final e in exerciseLibrary)
            KRow(
              title: e.name,
              subtitle: e.primary.map((m) => m.label).join(', '),
              onTap: () => Navigator.pop(context, e),
            ),
        ],
      ),
    );
