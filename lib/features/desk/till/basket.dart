import 'package:flutter/foundation.dart';

import '../../../data/data.dart';

/// What someone is about to pay for at the desk.
class Basket extends ChangeNotifier {
  final Map<String, int> _items = {};
  String? _buyer;

  /// Product id to quantity, in the order things were put in.
  Map<String, int> get items => Map.unmodifiable(_items);

  /// The member it is for. Null for someone without an account.
  String? get buyer => _buyer;
  set buyer(String? id) {
    if (id == _buyer) return;
    _buyer = id;
    notifyListeners();
  }

  int of(String productId) => _items[productId] ?? 0;
  int get count => _items.values.fold(0, (s, n) => s + n);
  bool get isEmpty => _items.isEmpty;

  void put(String productId, int quantity) {
    if (quantity == of(productId)) return;
    quantity <= 0 ? _items.remove(productId) : _items[productId] = quantity;
    notifyListeners();
  }

  void clear() {
    _items.clear();
    _buyer = null;
    notifyListeners();
  }

  /// What it costs. Products that are no longer sold don't count.
  int totalIn(GymState gym, {Map<String, int> without = const {}}) {
    var sum = 0;
    for (final MapEntry(key: id, value: n) in _items.entries) {
      sum += (gym.product(id)?.price ?? 0) * (n - (without[id] ?? 0));
    }
    return sum;
  }
}
