import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:intl/intl.dart';

class OrderDetailScreen extends StatelessWidget {
  final String orderId;
  final Map<dynamic, dynamic> orderData;

  const OrderDetailScreen({
    super.key,
    required this.orderId,
    required this.orderData,
  });

  // Widget helper để hiển thị một hàng thông tin
  Widget _buildDetailRow(BuildContext context, IconData icon, String title, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: Theme.of(context).primaryColor),
          const SizedBox(width: 12),
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 16),
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currencyFormatter =
        NumberFormat.currency(locale: 'vi_VN', symbol: 'đ');
    final products = orderData['products'] as Map<dynamic, dynamic>? ?? {};

    return Scaffold(
      appBar: AppBar(
        title: const Text('Chi tiết Đơn hàng'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Card(
          elevation: 4,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Thông tin khách hàng
                const Text(
                  'Thông tin Người nhận',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const Divider(),
                _buildDetailRow(context, Icons.person, 'Khách hàng:', orderData['customerName'] ?? 'N/A'),
                _buildDetailRow(context, Icons.phone, 'Số điện thoại:', orderData['customerPhone'] ?? 'N/A'),
                _buildDetailRow(context, Icons.home, 'Địa chỉ:', orderData['customerAddress'] ?? 'N/A'),
                _buildDetailRow(
                  context,
                  Icons.calendar_today,
                  'Ngày đặt:',
                  DateFormat('dd/MM/yyyy kk:mm').format(DateTime.parse(orderData['createdAt'])),
                ),
                const SizedBox(height: 20),

                // Chi tiết sản phẩm
                const Text(
                  'Sản phẩm đã đặt',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const Divider(),
                ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: products.length,
                  itemBuilder: (ctx, index) {
                    final productData = products.values.elementAt(index);
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(productData['title']),
                      subtitle: Text(
                          'Giá: ${currencyFormatter.format(productData['price'])}'),
                      trailing: Text('x ${productData['quantity']}'),
                    );
                  },
                ),
                const Divider(),
                
                // Chi tiết thanh toán
                _buildDetailRow(
                  context,
                  Icons.receipt,
                  'Tạm tính:',
                  currencyFormatter.format(orderData['originalAmount'] ?? orderData['totalAmount']),
                ),
                if (orderData['appliedCode'] != null)
                  _buildDetailRow(
                    context,
                    Icons.local_offer,
                    'Giảm giá (${orderData['appliedCode']}):',
                    '-${currencyFormatter.format(orderData['discountAmount'])}',
                  ),
                _buildDetailRow(
                  context,
                  Icons.monetization_on,
                  'Tổng cộng:',
                  currencyFormatter.format(orderData['totalAmount']),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
