import 'package:flutter/foundation.dart';
import 'package:firebase_database/firebase_database.dart';
import '../models/cart_item.dart';
import '../models/product.dart';

class CartProvider with ChangeNotifier {
  final Map<String, CartItem> _items = {};
  String? _appliedVoucherCode;
  int _discountPercentage = 0;

  Map<String, CartItem> get items {
    return {..._items};
  }

  int get itemCount {
    return _items.length;
  }

  double get totalAmount {
    var total = 0.0;
    _items.forEach((key, cartItem) {
      total += cartItem.product.price * cartItem.quantity;
    });
    return total;
  }

  // SỬA Ở ĐÂY: Thêm các getter mới cho voucher
  double get discountAmount {
    return totalAmount * (_discountPercentage / 100);
  }

  double get finalTotalAmount {
    final discountedTotal = totalAmount - discountAmount;
    return discountedTotal < 0 ? 0 : discountedTotal;
  }

  String? get appliedVoucherCode => _appliedVoucherCode;

  get appliedCode => null;

  // SỬA Ở ĐÂY: Thêm hàm áp dụng voucher
  Future<String> applyVoucher(String code) async {
    final upperCaseCode = code.toUpperCase();
    final voucherRef = FirebaseDatabase.instance.ref('vouchers/$upperCaseCode');
    final snapshot = await voucherRef.get();

    if (snapshot.exists) {
      final voucherData = snapshot.value as Map;
      _appliedVoucherCode = upperCaseCode;
      _discountPercentage = voucherData['discount'] as int;
      notifyListeners();
      return 'Áp dụng voucher thành công! Bạn được giảm $_discountPercentage%.';
    } else {
      _appliedVoucherCode = null;
      _discountPercentage = 0;
      notifyListeners();
      return 'Mã voucher không hợp lệ hoặc đã hết hạn.';
    }
  }

  void addItem(Product product) {
    if (_items.containsKey(product.id)) {
      _items.update(
        product.id,
        (existingCartItem) => CartItem(
          id: existingCartItem.id,
          product: existingCartItem.product,
          quantity: existingCartItem.quantity + 1,
        ),
      );
    } else {
      _items.putIfAbsent(
        product.id,
        () => CartItem(
          id: DateTime.now().toString(),
          product: product,
          quantity: 1,
        ),
      );
    }
    notifyListeners();
  }

  void removeSingleItem(String productId) {
    if (!_items.containsKey(productId)) {
      return;
    }
    if (_items[productId]!.quantity > 1) {
      _items.update(
        productId,
        (existingCartItem) => CartItem(
          id: existingCartItem.id,
          product: existingCartItem.product,
          quantity: existingCartItem.quantity - 1,
        ),
      );
    } else {
      _items.remove(productId);
    }
    notifyListeners();
  }

  void removeItem(String productId) {
    _items.remove(productId);
    notifyListeners();
  }

  void clearCart() {
    _items.clear();
    // Xóa cả voucher khi xóa giỏ hàng
    _appliedVoucherCode = null;
    _discountPercentage = 0;
    notifyListeners();
  }

  Future applyCode(String text) async {}
}

