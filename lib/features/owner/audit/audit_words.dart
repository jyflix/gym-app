import 'package:flutter/widgets.dart' show IconData;

import '../../../core/core.dart';
import '../../../data/data.dart';

extension AuditLook on AuditKind {
  String get label => switch (this) {
    AuditKind.access => 'Permissions',
    AuditKind.money => 'Money',
    AuditKind.people => 'People',
    AuditKind.desk => 'Front desk',
    AuditKind.training => 'Training',
    AuditKind.building => 'Building',
    AuditKind.club => 'Club',
  };

  IconData get icon => switch (this) {
    AuditKind.access => Ph.key,
    AuditKind.money => Ph.wallet,
    AuditKind.people => Ph.usersThree,
    AuditKind.desk => Ph.desk,
    AuditKind.training => Ph.barbell,
    AuditKind.building => Ph.wrench,
    AuditKind.club => Ph.calendarDots,
  };
}

/// Entries that match everything that was asked for.
List<AuditEntry> findEntries(
  GymState g, {
  AuditKind? kind,
  String? by,
  String words = '',
}) {
  final parts = words.toLowerCase().split(' ').where((w) => w.isNotEmpty);
  return [
    for (final e in g.audit)
      if ((kind == null || e.kind == kind) && (by == null || e.by == by))
        if ('${e.text} ${g.person(e.by).name}'.toLowerCase() case final text
            when parts.every(text.contains))
          e,
  ];
}
