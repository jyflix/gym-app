/// The parts of the club.
enum Zone {
  frontDesk('Front desk', 'Check-in, café bar and the pro shop.'),
  platforms('Platforms', 'Six oak lifting platforms with bumper plates.'),
  strength('Strength floor', 'Racks, benches and dumbbells up to 60 kg.'),
  machines('Machines', 'Cables and machines that guide the movement.'),
  cardio('Cardio deck', 'Treadmills, bikes and rowers by the window.'),
  studio('Studio', 'Classes: strength, yoga, boxing, spin.'),
  recovery('Recovery', 'Sauna, ice bath and stretching mats.'),
  lockers('Locker rooms', 'Showers and sixty day lockers.');

  const Zone(this.label, this.blurb);

  final String label;
  final String blurb;
}
