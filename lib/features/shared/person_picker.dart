import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../core/widgets/avatar.dart';
import '../../domain/domain.dart';

/// Lets someone pick a person from a searchable sheet. Returns null when it is
/// closed without a choice.
///
/// [note] adds a line under each name, such as "Inside since 5 pm".
Future<Person?> pickPerson(
  BuildContext context, {
  required String title,
  required List<Person> people,
  String? Function(Person p)? note,
  String empty = 'Nobody by that name.',
}) => showKSheet<Person>(
  context,
  title: title,
  builder: (context) => _Picker(people: people, note: note, empty: empty),
);

class _Picker extends StatefulWidget {
  const _Picker({
    required this.people,
    required this.note,
    required this.empty,
  });

  final List<Person> people;
  final String? Function(Person p)? note;
  final String empty;

  @override
  State<_Picker> createState() => _PickerState();
}

class _PickerState extends State<_Picker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final q = _query.trim().toLowerCase();
    final digits = q.replaceAll(RegExp('[^0-9]'), '');
    final found = [
      for (final p in widget.people)
        if (q.isEmpty ||
            p.name.toLowerCase().contains(q) ||
            (digits.length >= 3 &&
                p.phone.replaceAll(RegExp('[^0-9]'), '').contains(digits)))
          p,
    ];
    // What the keyboard leaves, less the title and the search field above it.
    final room =
        MediaQuery.sizeOf(context).height -
        MediaQuery.viewInsetsOf(context).bottom;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KSearchField(
          hint: 'Name or phone number',
          onChanged: (v) => setState(() => _query = v),
        ),
        const V(Gap.md),
        SizedBox(
          height: math.max(120, math.min(room * .46, room * .92 - 190)),
          child: found.isEmpty
              ? Center(
                  child: Text(widget.empty, style: KType.body.tint(k.muted)),
                )
              : ListView.builder(
                  itemCount: found.length,
                  itemBuilder: (context, i) {
                    final p = found[i];
                    return KRow(
                      title: p.name,
                      subtitle: widget.note?.call(p),
                      leading: PersonAvatar(look: p.look),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      onTap: () => Navigator.pop(context, p),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
