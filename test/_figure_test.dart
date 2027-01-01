import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:knurl/core/core.dart';
import 'package:knurl/core/figure/clips.dart';
import 'package:knurl/core/figure/figure_painter.dart';
import 'package:knurl/core/figure/rig.dart';
import 'support/film.dart';

void main() {
  const only = String.fromEnvironment('ONLY');
  testWidgets('figures', (t) async {
    final clips = motionClips.values.where((c) => only.isEmpty || only.split(',').contains(c.id)).toList();
    await film(t, 'figures', Builder(builder: (c) => Column(children: [
      for (final clip in clips) Row(children: [for (var i = 0; i < 8; i++) SizedBox(width: 190, height: 210, child: Stack(children: [
        Positioned.fill(child: CustomPaint(painter: FigurePainter(clip: clip, phase: AlwaysStoppedAnimation(i / 8), style: FigureStyle.onFloor(c.k), showTrack: true))),
        Text('${clip.id} ${i / 8} ${clip.at(i / 8).$3 ?? ''}', style: KType.micro.tint(c.k.onFloorMuted)),
      ]))]),
    ])), size: Size(190.0 * 8, 210.0 * clips.length), onFloor: true, at: const [0]);
  });
}
