import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import '../providers/cart_provider.dart';

// Chuyển thành StatefulWidget để quản lý controller
class CartScreen extends StatefulWidget {
  const CartScreen({super.key});

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  final _codeController = TextEditingController();

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  // Hàm hiển thị dialog nhập thông tin (giữ nguyên)
  Future<void> _showOrderDialog(
      BuildContext context, CartProvider cart) async {
    final formKey = GlobalKey<FormState>();
    String customerName = '';
    String customerAddress = '';
    String customerPhone = '';

    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext ctx) {
        return AlertDialog(
          title: const Text('Thông tin đặt hàng'),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  TextFormField(
                    decoration: const InputDecoration(
                      labelText: 'Họ và tên',
                      icon: Icon(Icons.person),
                    ),
                    textCapitalization: TextCapitalization.words,
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Vui lòng nhập họ tên';
                      }
                      return null;
                    },
                    onSaved: (value) {
                      customerName = value!;
                    },
                  ),
                  TextFormField(
                    decoration: const InputDecoration(
                      labelText: 'Địa chỉ giao hàng',
                      icon: Icon(Icons.home),
                    ),
                    textCapitalization: TextCapitalization.sentences,
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Vui lòng nhập địa chỉ';
                      }
                      return null;
                    },
                    onSaved: (value) {
                      customerAddress = value!;
                    },
                  ),
                  TextFormField(
                    decoration: const InputDecoration(
                      labelText: 'Số điện thoại',
                      icon: Icon(Icons.phone),
                    ),
                    keyboardType: TextInputType.phone,
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Vui lòng nhập số điện thoại';
                      }
                      return null;
                    },
                    onSaved: (value) {
                      customerPhone = value!;
                    },
                  ),
                ],
              ),
            ),
          ),
          actions: <Widget>[
            TextButton(
              child: const Text('Hủy'),
              onPressed: () {
                Navigator.of(ctx).pop();
              },
            ),
            ElevatedButton(
              child: const Text('Xác nhận'),
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  formKey.currentState!.save();
                  Navigator.of(ctx).pop();
                  _processOrder(context, cart, customerName, customerAddress,
                      customerPhone);
                }
              },
            ),
          ],
        );
      },
    );
  }

  // Cập nhật hàm xử lý đơn hàng
  void _processOrder(
    BuildContext context,
    CartProvider cart,
    String name,
    String address,
    String phone,
  ) async {
    EasyLoading.show(
      status: 'Đang xử lý đơn hàng...',
      maskType: EasyLoadingMaskType.black,
    );

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        throw Exception('Người dùng chưa đăng nhập!');
      }

      final newOrderRef = FirebaseDatabase.instance.ref().child('orders').push();
      final productsData = cart.items.map((prodId, cartItem) {
        return MapEntry(prodId, {
          'title': cartItem.product.title,
          'quantity': cartItem.quantity,
          'price': cartItem.product.price,
        });
      });

      await newOrderRef.set({
        'userId': user.uid,
        'customerName': name,
        'customerAddress': address,
        'customerPhone': phone,
        'totalAmount': cart.finalTotalAmount,
        'originalAmount': cart.totalAmount,
        'appliedCode': cart.appliedCode,
        'discountAmount': cart.discountAmount,
        'createdAt': DateTime.now().toIso8601String(),
        'products': productsData,
        // SỬA Ở ĐÂY: Thêm trạng thái chờ xử lý cho đơn hàng mới
        'status': 'Pending', 
      });



      await Future.delayed(const Duration(seconds: 3));
      EasyLoading.dismiss();
      cart.clearCart();

      // Hiển thị dialog thành công (giữ nguyên)
      final navigator = Navigator.of(context);
      navigator.popUntil((route) => route.isFirst);
      showDialog(
        context: navigator.context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15.0),
          ),
          title: const Text('Thành công!', textAlign: TextAlign.center),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: const <Widget>[
              Icon(Icons.check_circle_outline, color: Colors.green, size: 70),
              SizedBox(height: 16),
              Text('Cảm ơn bạn đã mua hàng.'),
            ],
          ),
          actions: <Widget>[
            Center(
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 30, vertical: 12),
                ),
                child: const Text('OK',
                    style: TextStyle(fontSize: 16, color: Colors.white)),
                onPressed: () {
                  Navigator.of(ctx).pop();
                },
              ),
            )
          ],
        ),
      );
    } catch (error) {
      EasyLoading.dismiss();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đặt hàng thất bại: ${error.toString()}')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final currencyFormatter =
        NumberFormat.currency(locale: 'vi_VN', symbol: 'đ');
    // Dùng Consumer để tự động rebuild khi cart thay đổi
    return Consumer<CartProvider>(
      builder: (context, cart, child) {
        final cartItemsList = cart.items.values.toList();

        return Scaffold(
          appBar: AppBar(
            title: const Text('Giỏ hàng của bạn'),
          ),
          body: Column(
            children: <Widget>[
              // Giao diện tổng tiền
              Card(
                margin: const EdgeInsets.all(15),
                child: Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Tạm tính'),
                          Text(currencyFormatter.format(cart.totalAmount)),
                        ],
                      ),
                      if (cart.appliedCode != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8.0),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('Giảm giá (${cart.appliedCode})'),
                              Text(
                                '- ${currencyFormatter.format(cart.discountAmount)}',
                                style: const TextStyle(color: Colors.green),
                              ),
                            ],
                          ),
                        ),
                      const Divider(),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          const Text('Tổng cộng',
                              style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold)),
                          Text(
                            currencyFormatter.format(cart.finalTotalAmount),
                            style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: cart.totalAmount <= 0
                              ? null
                              : () {
                                  _showOrderDialog(context, cart);
                                },
                          child: const Text('TIẾN HÀNH ĐẶT HÀNG'),
                        ),
                      )
                    ],
                  ),
                ),
              ),
              // Ô nhập mã
              Card(
                margin:
                    const EdgeInsets.symmetric(horizontal: 15, vertical: 4),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 15, vertical: 5),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _codeController,
                          decoration: const InputDecoration(
                            labelText: 'Nhập mã giảm giá / đổi thưởng',
                            border: InputBorder.none,
                          ),
                          textCapitalization:
                              TextCapitalization.characters,
                        ),
                      ),
                      TextButton(
                        onPressed: () async {
                          if (_codeController.text.isEmpty) return;
                          final result =
                              await cart.applyCode(_codeController.text);
                          if (mounted) {
                            ScaffoldMessenger.of(context)
                                .showSnackBar(SnackBar(content: Text(result)));
                          }
                          _codeController.clear();
                          FocusScope.of(context).unfocus();
                        },
                        child: const Text('Áp dụng'),
                      )
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              // Danh sách sản phẩm
              Expanded(
                child: ListView.builder(
                  itemCount: cartItemsList.length,
                  itemBuilder: (ctx, i) {
                    final cartItem = cartItemsList[i];
                    return Card(
                      margin: const EdgeInsets.symmetric(
                          horizontal: 15, vertical: 5),
                      elevation: 4,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(8.0),
                        child: ListTile(
                          leading: ClipRRect(
                            borderRadius: BorderRadius.circular(8.0),
                            child: SizedBox(
                              width: 60,
                              height: 60,
                              child: Image.memory(
                                base64Decode(cartItem.product.imageUrl),
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                          title: Text(cartItem.product.title),
                          subtitle: Text(
                              'Giá: ${currencyFormatter.format(cartItem.product.price)}'),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.remove, size: 20),
                                onPressed: () {
                                  cart.removeSingleItem(cartItem.product.id);
                                },
                              ),
                              Text('${cartItem.quantity}',
                                  style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold)),
                              IconButton(
                                icon: const Icon(Icons.add, size: 20),
                                onPressed: () {
                                  cart.addItem(cartItem.product);
                                },
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete,
                                    color: Colors.red),
                                onPressed: () {
                                  cart.removeItem(cartItem.product.id);
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              )
            ],
          ),
        );
      },
    );
  }
}

