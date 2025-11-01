import 'product.dart';

class CartItem {
  final String id; // id của cart item, khác với product id
  final Product product;
  int quantity;

  CartItem({
    required this.id,
    required this.product,
    this.quantity = 1,
  });
}
