import 'package:flutter/widgets.dart';

/// One typeface, two axes. Archivo runs from condensed (62) to extended (125)
/// and from thin (100) to black (900), so the same family sets both the quiet
/// body text and the wide lettering you find cast into a plate.
///
/// Styles carry no colour: they inherit it, or take one with [KTextStyle.tint].
abstract final class KType {
  static const family = 'Archivo';

  static TextStyle make(
    double size, {
    double weight = 430,
    double width = 100,
    double height = 1.4,
    double spacing = 0,
  }) => TextStyle(
    fontFamily: family,
    fontSize: size,
    height: height,
    letterSpacing: spacing,
    leadingDistribution: TextLeadingDistribution.even,
    fontVariations: [
      FontVariation('wght', weight),
      FontVariation('wdth', width),
    ],
  );

  /// The one number a screen is about.
  static final hero = make(
    72,
    weight: 800,
    width: 125,
    height: 1,
    spacing: -1.6,
  );

  /// Screen titles.
  static final display = make(
    30,
    weight: 800,
    width: 122,
    height: 1.08,
    spacing: -.4,
  );

  /// Card and section headlines.
  static final title = make(
    21,
    weight: 760,
    width: 117,
    height: 1.18,
    spacing: -.15,
  );

  /// Row titles and small headings.
  static final heading = make(16.5, weight: 690, width: 110, height: 1.25);

  /// Numbers inside stat tiles.
  static final figure = make(
    27,
    weight: 780,
    width: 120,
    height: 1.05,
    spacing: -.4,
  );

  static final body = make(15.5, height: 1.45);
  static final strong = make(15.5, weight: 620, width: 102, height: 1.35);

  /// Buttons, chips, tabs.
  static final label = make(14, weight: 640, width: 105, height: 1.25);
  static final caption = make(13, weight: 480, height: 1.35);

  /// Tab labels and tiny tags. The smallest text in the app.
  static final micro = make(11.5, weight: 600, width: 102, height: 1.2);
}

extension KTextStyle on TextStyle {
  TextStyle tint(Color color) => copyWith(color: color);
  TextStyle size(double size) => copyWith(fontSize: size);

  double _axis(String tag, double fallback) {
    for (final v in fontVariations ?? const <FontVariation>[]) {
      if (v.axis == tag) return v.value;
    }
    return fallback;
  }

  double get axisWeight => _axis('wght', 430);
  double get axisWidth => _axis('wdth', 100);

  /// Same style at another weight, 100 to 900.
  TextStyle weight(double w) => flex(weight: w);

  /// Same style at another width, 62 to 125.
  TextStyle wide(double w) => flex(width: w);

  /// Same style at another weight and width, in whole steps of 10 and 1.
  ///
  /// The text engine keeps every cut of the font it has ever drawn, about 40 KB
  /// each, until the app closes. An animation that passes through endless ones in
  /// between fills up the phone, so none may leave these steps.
  TextStyle flex({double? weight, double? width}) => copyWith(
    fontVariations: [
      FontVariation(
        'wght',
        ((weight ?? axisWeight) / 10).roundToDouble().clamp(10, 90) * 10,
      ),
      FontVariation(
        'wdth',
        (width ?? axisWidth).roundToDouble().clamp(62, 125),
      ),
    ],
  );

  /// Equal-width digits, for columns and running timers.
  TextStyle get tabular =>
      copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
}
