import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:intl/intl.dart';
import '../models/product.dart';
import '../providers/cart_provider.dart';
import '../screens/product_detail_screen.dart';
import '../screens/edit_product_screen.dart';

class ProductItem extends StatelessWidget {
  final Product product;
  final bool isAdmin;
  // Thêm biến để nhận số lượng đã bán
  final int soldCount;

  const ProductItem({
    super.key,
    required this.product,
    required this.isAdmin,
    required this.soldCount,
  });

  @override
  Widget build(BuildContext context) {
    final cart = Provider.of<CartProvider>(context, listen: false);
    final currencyFormatter =
        NumberFormat.currency(locale: 'vi_VN', symbol: 'đ');

    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: GridTile(
        footer: GridTileBar(
          backgroundColor: Colors.black87,
          title: Text(product.title, textAlign: TextAlign.center),
          // Dùng Column để hiển thị cả giá và số lượng đã bán
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                currencyFormatter.format(product.price),
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 12),
              ),
              // Chỉ hiển thị khi đã bán được ít nhất 1 sản phẩm
              if (soldCount > 0)
                Text(
                  'Đã bán: $soldCount',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.grey, fontSize: 10),
                ),
            ],
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // SỬA Ở ĐÂY: Chỉ hiển thị nút "Thêm vào giỏ hàng" cho người dùng thường
              if (!isAdmin)
                Consumer<CartProvider>(
                  builder: (ctx, cartData, child) => IconButton(
                    icon: Icon(
                      cartData.items.containsKey(product.id)
                          ? Icons.shopping_cart
                          : Icons.add_shopping_cart,
                    ),
                    onPressed: () {
                      cart.addItem(product);
                      ScaffoldMessenger.of(context).hideCurrentSnackBar();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Đã thêm "${product.title}" vào giỏ!'),
                          duration: const Duration(seconds: 2),
                        ),
                      );
                    },
                    color: Theme.of(context).colorScheme.secondary,
                  ),
                ),
              // Chỉ admin mới thấy các nút quản lý
              if (isAdmin)
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.edit, color: Colors.white),
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (ctx) =>
                                EditProductScreen(productToEdit: product),
                          ),
                        );
                      },
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete, color: Colors.red),
                      onPressed: () async {
                        final confirmed = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: const Text('Bạn chắc chứ?'),
                            content: const Text(
                                'Bạn có muốn xóa sản phẩm này không?'),
                            actions: [
                              TextButton(
                                  child: const Text('Không'),
                                  onPressed: () =>
                                      Navigator.of(ctx).pop(false)),
                              TextButton(
                                  child: const Text('Có'),
                                  onPressed: () =>
                                      Navigator.of(ctx).pop(true)),
                            ],
                          ),
                        );
                        if (confirmed == true) {
                          await FirebaseDatabase.instance
                              .ref('products/${product.id}')
                              .remove();
                        }
                      },
                    ),
                  ],
                ),
            ],
          ),
        ),
        child: GestureDetector(
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (ctx) => ProductDetailScreen(product: product),
              ),
            );
          },
          child: Image.memory(
            base64Decode(product.imageUrl),
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) {
              return const Center(
                  child: Icon(Icons.broken_image, color: Colors.grey));
            },
          ),
        ),
      ),
    );
  }
}

