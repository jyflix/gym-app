/// What a person's drawn portrait looks like. Chosen by the person, or by the
/// seed data, and never guessed from their name.
class const AvatarLook({
  /// Skin tone, 0 (lightest) to 5 (darkest).
  final int skin = 2,

  /// 0 shaved, 1 short, 2 side part, 3 curly, 4 afro, 5 bob, 6 long, 7 bun,
  /// 8 ponytail, 9 locs.
  final int hair = 1,

  /// 0 black, 1 dark brown, 2 chestnut, 3 copper, 4 blond, 5 silver.
  final int hairColor = 0,

  /// Shirt colour, 0 to 6, in plate order.
  final int top = 1,

  /// 0 none, 1 stubble, 2 short beard, 3 full beard, 4 moustache.
  final int beard = 0,

  /// 0 none, 1 glasses, 2 headband, 3 cap, 4 headphones, 5 a turban with a
  /// beard or a shaved head, otherwise a hijab.
  final int extra = 0,
}) {
  new fromJson(Map<String, dynamic> j)
    : this(
        skin: j['skin'] as int? ?? 2,
        hair: j['hair'] as int? ?? 1,
        hairColor: j['hairColor'] as int? ?? 0,
        top: j['top'] as int? ?? 1,
        beard: j['beard'] as int? ?? 0,
        extra: j['extra'] as int? ?? 0,
      );

  static const skins = 6;
  static const hairs = 10;
  static const hairColors = 6;
  static const tops = 7;
  static const beards = 5;
  static const extras = 6;

  Map<String, dynamic> toJson() => {
    'skin': skin,
    'hair': hair,
    'hairColor': hairColor,
    'top': top,
    'beard': beard,
    'extra': extra,
  };

  AvatarLook copyWith({
    int? skin,
    int? hair,
    int? hairColor,
    int? top,
    int? beard,
    int? extra,
  }) => AvatarLook(
    skin: skin ?? this.skin,
    hair: hair ?? this.hair,
    hairColor: hairColor ?? this.hairColor,
    top: top ?? this.top,
    beard: beard ?? this.beard,
    extra: extra ?? this.extra,
  );

  @override
  bool operator ==(Object other) =>
      other is AvatarLook &&
      other.skin == skin &&
      other.hair == hair &&
      other.hairColor == hairColor &&
      other.top == top &&
      other.beard == beard &&
      other.extra == extra;

  @override
  int get hashCode => Object.hash(skin, hair, hairColor, top, beard, extra);
}
