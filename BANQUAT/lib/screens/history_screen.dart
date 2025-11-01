import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:intl/intl.dart';
import 'order_detail_screen.dart'; // Thêm import này

// Lớp mô hình để gộp chung đơn hàng và thông báo
class ActivityItem {
  final String id;
  final DateTime timestamp;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color iconColor;
  final Map<dynamic, dynamic>? products;
  final String? status; // Thêm trường status
  final Map<dynamic, dynamic> fullData; // Thêm để lưu trữ toàn bộ dữ liệu đơn hàng

  ActivityItem({
    required this.id,
    required this.timestamp,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.iconColor,
    required this.fullData,
    this.products,
    this.status,
  });
}

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  late Future<List<ActivityItem>> _activityFuture;

  @override
  void initState() {
    super.initState();
    _activityFuture = _fetchActivities();
  }

  // Hàm lấy và gộp dữ liệu từ orders và notifications
  Future<List<ActivityItem>> _fetchActivities() async {
    final List<ActivityItem> loadedItems = [];
    final currentUser = FirebaseAuth.instance.currentUser;
    final currencyFormatter =
        NumberFormat.currency(locale: 'vi_VN', symbol: 'đ');

    // 1. Lấy đơn hàng của người dùng hiện tại
    if (currentUser != null) {
      final ordersRef = FirebaseDatabase.instance
          .ref('orders')
          .orderByChild('userId')
          .equalTo(currentUser.uid);
      final ordersSnapshot = await ordersRef.get();

      if (ordersSnapshot.exists) {
        final ordersData = ordersSnapshot.value as Map<dynamic, dynamic>;
        ordersData.forEach((orderId, orderData) {
          loadedItems.add(ActivityItem(
            id: orderId,
            timestamp: DateTime.parse(orderData['createdAt']),
            title:
                'Đơn hàng: ${currencyFormatter.format(orderData['totalAmount'])}',
            subtitle:
                'Ngày đặt: ${DateFormat('dd/MM/yyyy kk:mm').format(DateTime.parse(orderData['createdAt']))}',
            icon: Icons.receipt_long,
            iconColor: Colors.blue,
            products: orderData['products'],
            status: orderData['status'], // Lấy trạng thái từ database
            fullData: orderData, // Lưu toàn bộ dữ liệu
          ));
        });
      }
    }

    // 2. Lấy tất cả thông báo
    final notificationsRef = FirebaseDatabase.instance.ref('notifications');
    final notificationsSnapshot = await notificationsRef.get();
    if (notificationsSnapshot.exists) {
      final notificationsData =
          notificationsSnapshot.value as Map<dynamic, dynamic>;
      notificationsData.forEach((notifId, notifData) {
        final notifType = notifData['type'];
        if (notifType == 'voucher_deleted') {
          loadedItems.add(ActivityItem(
            id: notifId,
            timestamp: DateTime.parse(notifData['timestamp']),
            title: 'Voucher không khả dụng',
            subtitle: notifData['message'],
            icon: Icons.cancel_outlined,
            iconColor: Colors.red,
            fullData: notifData,
          ));
        } else {
          loadedItems.add(ActivityItem(
            id: notifId,
            timestamp: DateTime.parse(notifData['timestamp']),
            title: 'Thông báo voucher mới!',
            subtitle: notifData['message'],
            icon: Icons.card_giftcard,
            iconColor: Colors.orange,
            fullData: notifData,
          ));
        }
      });
    }

    // 3. Sắp xếp
    loadedItems.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return loadedItems;
  }
  
  // Helper để lấy text và màu cho status
  (String, Color) _getStatusInfo(String? status) {
    if (status == 'Confirmed') {
      return ('Đã xác nhận', Colors.green);
    }
    // Mặc định là Đang chờ xử lý
    return ('Đang chờ xử lý', Colors.orange);
  }


  @override
  Widget build(BuildContext context) {
    final currencyFormatter =
        NumberFormat.currency(locale: 'vi_VN', symbol: 'đ');
    return Scaffold(
      appBar: AppBar(
        title: const Text('Thông báo & Lịch sử'),
      ),
      body: FutureBuilder<List<ActivityItem>>(
        future: _activityFuture,
        builder: (ctx, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return const Center(child: Text('Đã có lỗi xảy ra!'));
          }
          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return const Center(child: Text('Chưa có hoạt động nào.'));
          }

          final activities = snapshot.data!;

          return ListView.builder(
            itemCount: activities.length,
            itemBuilder: (ctx, i) {
              final item = activities[i];

              // Nếu là đơn hàng, hiển thị mục có thể nhấn vào
              if (item.products != null) {
                final statusInfo = _getStatusInfo(item.status);
                return Card(
                  margin:
                      const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
                  // SỬA Ở ĐÂY: Bọc trong InkWell để có thể nhấn vào
                  child: InkWell(
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (ctx) => OrderDetailScreen(
                            orderId: item.id,
                            orderData: item.fullData, // Truyền toàn bộ dữ liệu đơn hàng
                          ),
                        ),
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(12.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(item.icon, color: item.iconColor, size: 28),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(item.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                                    Text(item.subtitle, style: const TextStyle(color: Colors.grey, fontSize: 12)),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Chip(
                                label: Text(
                                  statusInfo.$1, // "Đang chờ xử lý" hoặc "Đã xác nhận"
                                  style: const TextStyle(color: Colors.white, fontSize: 12),
                                ),
                                backgroundColor: statusInfo.$2, // Màu cam hoặc xanh
                              ),
                            ],
                          ),
                          const Padding(
                            padding: EdgeInsets.only(top: 8.0),
                            child: Text('Nhấn để xem chi tiết...', style: TextStyle(color: Colors.blue, fontSize: 12, fontStyle: FontStyle.italic)),
                          )
                        ],
                      ),
                    ),
                  ),
                );
              }
              // Nếu là thông báo, hiển thị ListTile đơn giản
              else {
                return Card(
                  margin:
                      const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
                  child: ListTile(
                    leading: Icon(item.icon, color: item.iconColor),
                    title: Text(item.title,
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(item.subtitle),
                  ),
                );
              }
            },
          );
        },
      ),
    );
  }
}

