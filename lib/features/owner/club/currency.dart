import 'package:intl/intl.dart';

import '../../../data/data.dart';

/// The money signs a club can use, each with the way numbers are written where
/// it comes from.
enum Money {
  rupee('₹', 'en_IN', 'Rupee'),
  dollar(r'$', 'en_US', 'Dollar'),
  euro('€', 'de_DE', 'Euro'),
  pound('£', 'en_GB', 'Pound');

  const Money(this.sign, this.locale, this.label);

  final String sign;
  final String locale;
  final String label;

  static Money of(GymInfo info) =>
      values.firstWhere((m) => m.sign == info.currency, orElse: () => rupee);

  /// The way [amount] would be written with this sign.
  String write(int amount) =>
      '$sign${NumberFormat.decimalPattern(locale).format(amount)}';
}
