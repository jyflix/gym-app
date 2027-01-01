import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../core/figure/exercise_figure.dart';
import '../../core/figure/floor_map.dart';
import '../../core/widgets/avatar.dart';
import '../../data/data.dart';

/// First thing anyone sees. Four short pages; each one loads another plate on
/// the bar at the bottom.
class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  final _pages = PageController();
  int _at = 0;

  static const _plates = [Plate.green, Plate.blue, Plate.red];
  static const _kilos = [10.0, 20.0, 25.0];

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _next() {
    Haptics.fire(Haptic.light);
    if (Motion.reduced(context)) {
      _pages.jumpToPage(_at + 1);
    } else {
      _pages.nextPage(
        duration: const Duration(milliseconds: 520),
        curve: const Cubic(.3, 1, .4, 1),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final gutter = KScreen.pagePadding(context);
    final last = _at == 3;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: k.floor,
        body: RubberFloor(
          child: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: gutter.copyWith(top: 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'KNURL',
                          style: KType.heading
                              .flex(weight: 880, width: 125)
                              .tint(k.onFloor),
                        ),
                      ),
                      Pressable(
                        onTap: () => context.push('/login'),
                        scale: .94,
                        radius: 12,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(14, 12, 0, 12),
                          child: Text(
                            'Log in',
                            style: KType.label.tint(k.onFloor),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: PageView(
                    controller: _pages,
                    onPageChanged: (i) => setState(() => _at = i),
                    children: const [
                      _Page(
                        picture: _GripPicture(),
                        title: 'Get a grip.',
                        body: 'Knurl is the rough pattern cut into a barbell so it can\'t slip. It is also the name of your new gym.',
                      ),
                      _Page(
                        picture: ExerciseFigure(
                          'back_squat',
                          height: 290,
                          showTrack: true,
                          label: 'An athlete doing a back squat',
                        ),
                        title: 'Lift with a plan',
                        body: 'Every exercise is shown, every set is counted, and the app knows what you lifted last time.',
                      ),
                      _Page(
                        picture: _FloorPicture(),
                        title: 'See the floor first',
                        body: 'Know how busy it is before you leave home. Book a class, scan in, train.',
                      ),
                      _Page(
                        picture: _TeamPicture(),
                        title: 'People who know your name',
                        body: 'Coaches, a nutritionist and a front desk that answer in the app and on the floor.',
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: gutter.copyWith(top: 6, bottom: 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ExcludeSemantics(
                        child: Barbell(
                          perSide: _kilos.take(_at).toList().reversed.toList(),
                          colors: _plates.take(_at).toList().reversed.toList(),
                          height: 62,
                        ),
                      ),
                      const V(18),
                      KButton(
                        last ? 'Join the club' : 'Next',
                        kind: KButtonKind.floor,
                        expand: true,
                        onPressed: last ? () => context.push('/signup') : _next,
                      ),
                      const V(4),
                      Center(
                        child: Pressable(
                          onTap: () => context.push('/rack'),
                          scale: .95,
                          radius: 12,
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Text(
                              'Explore with a demo account',
                              style: KType.label.tint(k.onFloorMuted),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Page extends StatelessWidget {
  const _Page({required this.picture, required this.title, required this.body});

  final Widget picture;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final gutter = KScreen.pagePadding(context);
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: box.maxHeight),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: (box.maxHeight - 206).clamp(150, 330),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: SizedBox(width: box.maxWidth, child: picture),
                ),
              ),
              const V(Gap.xl),
              Padding(
                padding: gutter,
                child: FlexText(
                  title,
                  style: KType.display.size(34).tint(k.onFloor),
                  delay: const Duration(milliseconds: 180),
                ),
              ),
              const V(10),
              Padding(
                padding: gutter,
                child: Text(
                  body,
                  style: KType.body.size(17).tint(k.onFloorMuted),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GripPicture extends StatelessWidget {
  const _GripPicture();

  @override
  Widget build(BuildContext context) => const Knurling(height: 224, pitch: 21);
}

class _FloorPicture extends ConsumerWidget {
  const _FloorPicture();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(gymProvider.select((g) => g.visits));
    return FloorMap(people: ref.read(gymProvider).zoneCounts, height: 290);
  }
}

/// The team, popping up one after another.
class _TeamPicture extends ConsumerWidget {
  const _TeamPicture();

  static const _spots = [
    (Persona.trainer, Alignment(-.02, -.1), 128.0),
    (Persona.nutritionist, Alignment(-.82, -.62), 88.0),
    (Persona.reception, Alignment(.8, -.7), 92.0),
    ('t_kabir', Alignment(.86, .62), 84.0),
    ('t_tara', Alignment(-.78, .72), 92.0),
    (Persona.technician, Alignment(.16, .98), 74.0),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final people = ref.watch(gymProvider.select((g) => g.people));
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: SizedBox(
        height: 290,
        child: Stack(
          children: [
            for (final (i, (id, at, size)) in _spots.indexed)
              if (people.where((p) => p.id == id).firstOrNull case final p?)
                Align(
                  alignment: at,
                  child: Reveal(
                    index: i,
                    scale: .3,
                    mass: Mass.kg25,
                    delay: const Duration(milliseconds: 160),
                    child: PersonAvatar(
                      look: p.look,
                      size: size,
                      label: '${p.name}, ${p.role.label.toLowerCase()}',
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
