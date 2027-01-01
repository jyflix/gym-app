import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knurl/app/minute_clock.dart';

class _Clock extends StatefulWidget {
  const _Clock(this.onBuild);

  final ValueChanged<DateTime> onBuild;

  @override
  State<_Clock> createState() => _ClockState();
}

class _ClockState extends State<_Clock> with MinuteClock {
  @override
  Widget build(BuildContext context) {
    widget.onBuild(time);
    return const SizedBox();
  }
}

void main() {
  testWidgets('a screen follows the minute, also right after it opened', (
    tester,
  ) async {
    final start = DateTime(2027, 3, 10, 9, 59, 55);
    var gone = Duration.zero;
    final seen = <int>[];
    await withClock(Clock(() => start.add(gone)), () async {
      await tester.pumpWidget(_Clock((t) => seen.add(t.minute)));
      for (var i = 0; i < 12; i++) {
        gone += const Duration(seconds: 10);
        await tester.pump(const Duration(seconds: 10));
      }
    });
    // Once per minute and not every ten seconds.
    expect(seen, [59, 0, 1]);
  });

  testWidgets('a screen that slept for exactly an hour catches up', (
    tester,
  ) async {
    var time = DateTime(2027, 3, 10, 9, 20);
    final seen = <int>[];
    await withClock(Clock(() => time), () async {
      await tester.pumpWidget(_Clock((t) => seen.add(t.hour)));
      time = DateTime(2027, 3, 10, 10, 20, 30);
      await tester.pump(const Duration(seconds: 10));
    });
    expect(seen, [9, 10]);
  });
}
