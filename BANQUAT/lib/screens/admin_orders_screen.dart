import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:intl/intl.dart';

class AdminOrdersScreen extends StatefulWidget {
  const AdminOrdersScreen({super.key});

  @override
  State<AdminOrdersScreen> createState() => _AdminOrdersScreenState();
}

class _AdminOrdersScreenState extends State<AdminOrdersScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final DatabaseReference _ordersRef = FirebaseDatabase.instance.ref('orders');

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  // Ham de xac nhan don hang
  void _confirmOrder(String orderId) {
    _ordersRef.child(orderId).update({
      'status': 'Confirmed', // Cap nhat trang thai
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Quản lý Đơn hàng'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(icon: Icon(Icons.pending_actions), text: 'Đang chờ'),
            Tab(icon: Icon(Icons.check_circle), text: 'Đã xác nhận'),
          ],
        ),
      ),
      body: StreamBuilder(
        stream: _ordersRef.onValue,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || snapshot.data!.snapshot.value == null) {
            return const Center(child: Text('Không có đơn hàng nào.'));
          }

          final ordersData = snapshot.data!.snapshot.value as Map;
          final List<Map<String, dynamic>> pendingOrders = [];
          final List<Map<String, dynamic>> confirmedOrders = [];

          // Loc don hang vao 2 danh sach
          ordersData.forEach((orderId, orderData) {
            final order = Map<String, dynamic>.from(orderData as Map);
            order['id'] = orderId;
            if (order['status'] == 'Confirmed') {
              confirmedOrders.add(order);
            } else {
              // Mac dinh, neu khong phai 'Confirmed' (hoac null) thi la 'Pending'
              pendingOrders.add(order);
            }
          });

          // Sap xep (moi nhat len dau)
          pendingOrders.sort((a, b) => DateTime.parse(b['createdAt']).compareTo(DateTime.parse(a['createdAt'])));
          confirmedOrders.sort((a, b) => DateTime.parse(b['createdAt']).compareTo(DateTime.parse(a['createdAt'])));


          return TabBarView(
            controller: _tabController,
            children: [
              // Tab 1: Don hang dang cho
              _buildOrderList(pendingOrders, isPending: true),
              // Tab 2: Don hang da xac nhan
              _buildOrderList(confirmedOrders, isPending: false),
            ],
          );
        },
      ),
    );
  }

  // Widget de hien thi danh sach don hang
  Widget _buildOrderList(List<Map<String, dynamic>> orders, {required bool isPending}) {
    final currencyFormatter =
        NumberFormat.currency(locale: 'vi_VN', symbol: 'đ');

    if (orders.isEmpty) {
      return Center(child: Text('Không có đơn hàng nào trong mục này.'));
    }

    return ListView.builder(
      itemCount: orders.length,
      itemBuilder: (ctx, i) {
        final order = orders[i];
        final products = order['products'] as Map<dynamic, dynamic>? ?? {};

        return Card(
          margin: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
          elevation: 5,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          child: ExpansionTile(
            title: Text(
              '${order['customerName']}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text(
              'Tổng: ${currencyFormatter.format(order['totalAmount'])}',
            ),
            trailing: isPending
                ? ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.orange[700]),
                    child: const Text('Xác nhận', style: TextStyle(color: Colors.white)),
                    onPressed: () => _confirmOrder(order['id']),
                  )
                : const Icon(Icons.check_circle, color: Colors.green, size: 30),
            children: [
               Padding(
                 padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 10.0),
                 child: Column(
                   crossAxisAlignment: CrossAxisAlignment.start,
                   children: [
                     _buildDetailRow(Icons.phone, 'SĐT:', order['customerPhone']),
                     _buildDetailRow(Icons.home, 'Địa chỉ:', order['customerAddress']),
                     _buildDetailRow(Icons.calendar_today, 'Ngày đặt:', DateFormat('dd/MM/yyyy kk:mm').format(DateTime.parse(order['createdAt']))),
                     if (order['appliedCode'] != null)
                        _buildDetailRow(Icons.local_offer, 'Mã:', '${order['appliedCode']} (-${currencyFormatter.format(order['discountAmount'])})'),
                     
                     const Divider(height: 20),
                     Text('Chi tiết sản phẩm:', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      ...products.entries.map((productEntry) {
                        final productData = productEntry.value;
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(productData['title']),
                          subtitle: Text(
                              'Giá: ${currencyFormatter.format(productData['price'])}'),
                          trailing: Text('x ${productData['quantity']}'),
                        );
                      }).toList(),
                   ],
                 ),
               )
            ],
          ),
        );
      },
    );
  }

  // Helper widget de hien thi chi tiet don hang
  Widget _buildDetailRow(IconData icon, String title, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: Colors.grey[700]),
          const SizedBox(width: 8),
          Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(width: 5),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}

