import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knurl/data/data.dart';
import 'package:knurl/features/tech/job/job_screen.dart';
import 'package:knurl/features/tech/jobs/jobs_screen.dart';
import 'package:knurl/features/tech/machines/machine_screen.dart';
import 'package:knurl/features/tech/machines/machines_screen.dart';
import 'package:knurl/features/tech/map/map_screen.dart';
import 'package:knurl/features/tech/round/round_screen.dart';

import '../support/stage.dart';

const _ravi = Persona.technician;

void main() {
  group('fits every phone', () {
    for (final (name, screen) in <(String, Widget)>[
      ('jobs', const JobsScreen()),
      ('machines', const MachinesScreen()),
      ('round', const RoundScreen()),
      ('map', const MapScreen()),
      ('machine', const MachineScreen(id: 'tread3')),
      ('job that is gone', const JobScreen(id: 'gone')),
      ('machine that is gone', const MachineScreen(id: 'gone')),
    ]) {
      testWidgets(name, (tester) => expectFits(tester, screen, as: _ravi));
    }
  });
}
