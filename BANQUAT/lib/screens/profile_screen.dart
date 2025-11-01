import 'dart:convert';
import 'dart:io'; // Giữ nguyên import này theo file gốc
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../widgets/avatar_display.dart'; // Import widget mới

// Lớp mô hình cho khung viền
class Frame {
  final String name;
  final Color color;
  final double unlockThreshold;
  final String rank;

  Frame({
    required this.name,
    required this.color,
    required this.unlockThreshold,
    required this.rank,
  });
}

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _currentUser = FirebaseAuth.instance.currentUser;
  final DatabaseReference _userRef = FirebaseDatabase.instance.ref('users');

  double _totalSpent = 0.0;
  String _currentAvatar = '';
  String _currentFrame = 'none';
  bool _isLoading = true;

  // Danh sách các khung viền và mốc mở khóa
  final List<Frame> _frames = [
    Frame(name: 'Đồng', color: const Color(0xffcd7f32), unlockThreshold: 100000, rank: 'bronze'),
    Frame(name: 'Bạc', color: const Color(0xffc0c0c0), unlockThreshold: 200000, rank: 'silver'),
    Frame(name: 'Vàng', color: const Color(0xffffd700), unlockThreshold: 400000, rank: 'gold'),
    Frame(name: 'Kim Cương', color: const Color(0xffb9f2ff), unlockThreshold: 800000, rank: 'diamond'),
  ];

  @override
  void initState() {
    super.initState();
    _fetchUserData();
  }

  Future<void> _fetchUserData() async {
    if (_currentUser == null) {
      setState(() => _isLoading = false);
      return;
    }
    await _fetchTotalSpent(); // Lấy tổng chi tiêu
    await _fetchUserProfile(); // Lấy thông tin avatar/khung
    setState(() => _isLoading = false);
  }

  // SỬA Ở ĐÂY: Logic tính tổng chi tiêu chỉ dựa trên đơn hàng "Đã xác nhận"
  Future<void> _fetchTotalSpent() async {
    final ordersRef = FirebaseDatabase.instance
        .ref('orders')
        .orderByChild('userId')
        .equalTo(_currentUser!.uid);
    final snapshot = await ordersRef.get();
    if (snapshot.exists) {
      double total = 0.0;
      final ordersData = snapshot.value as Map<dynamic, dynamic>;
      ordersData.forEach((key, value) {
        // Chỉ cộng tiền của các đơn hàng có trạng thái là "Confirmed"
        if (value is Map && value['status'] == 'Confirmed') {
          total += (value['totalAmount'] as num).toDouble();
        }
      });
      // Cập nhật tổng chi tiêu đã được lọc
      if(mounted) {
        setState(() {
          _totalSpent = total;
        });
      }
    }
  }

  // Lấy thông tin avatar và khung đã chọn của người dùng
  Future<void> _fetchUserProfile() async {
    final snapshot = await _userRef.child(_currentUser!.uid).get();
    if (snapshot.exists) {
      final userData = snapshot.value as Map;
      if(mounted) {
        setState(() {
          _currentAvatar = userData['avatar'] ?? '';
          _currentFrame = userData['frame'] ?? 'none';
        });
      }
    }
  }

  // Hàm chọn và lưu avatar mới
  Future<void> _pickAndSaveAvatar() async {
    final picker = ImagePicker();
    final pickedImageFile = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 50,
      maxWidth: 400,
    );
    if (pickedImageFile == null) return;

    EasyLoading.show(status: 'Đang tải lên...');
    try {
      final bytes = await pickedImageFile.readAsBytes();
      final base64Image = base64Encode(bytes);
      await _userRef.child(_currentUser!.uid).update({'avatar': base64Image});
      setState(() {
        _currentAvatar = base64Image;
      });
      EasyLoading.showSuccess('Cập nhật thành công!');
    } catch (e) {
      EasyLoading.showError('Đã có lỗi xảy ra.');
    } finally {
      EasyLoading.dismiss();
    }
  }

  // Hàm lưu khung viền người dùng đã chọn
  Future<void> _selectFrame(String frameRank) async {
    await _userRef.child(_currentUser!.uid).update({'frame': frameRank});
    setState(() {
      _currentFrame = frameRank;
    });
  }

  @override
  Widget build(BuildContext context) {
    final currencyFormatter = NumberFormat.currency(locale: 'vi_VN', symbol: 'đ');

    return Scaffold(
      appBar: AppBar(title: const Text('Tài khoản & Khung viền')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                children: [
                  AvatarDisplay(
                    avatarBase64: _currentAvatar,
                    frameRank: _currentFrame,
                    radius: 60,
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton.icon(
                    onPressed: _pickAndSaveAvatar,
                    icon: const Icon(Icons.camera_alt),
                    label: const Text('Đổi Avatar'),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Tổng chi tiêu  ${currencyFormatter.format(_totalSpent)}',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const Divider(height: 30),
                  const Text(
                    'Chọn Khung Viền',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _frames.length,
                    itemBuilder: (ctx, index) {
                      final frame = _frames[index];
                      // Kiểm tra xem người dùng đã đủ điều kiện mở khóa chưa
                      final isUnlocked = _totalSpent >= frame.unlockThreshold;
                      return Card(
                        color: isUnlocked ? Colors.white : Colors.grey[300],
                        child: ListTile(
                          leading: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: frame.color, width: 3),
                            ),
                          ),
                          title: Text(frame.name),
                          subtitle: Text(
                              'Mở khóa: ${currencyFormatter.format(frame.unlockThreshold)}'),
                          trailing: isUnlocked
                              ? (_currentFrame == frame.rank
                                  ? const Icon(Icons.check_circle, color: Colors.green) // Đã chọn
                                  : const Icon(Icons.circle_outlined)) // Chưa chọn
                              : const Icon(Icons.lock, color: Colors.black54), // Bị khóa
                          onTap: isUnlocked
                              ? () => _selectFrame(frame.rank) // Cho phép chọn nếu đã mở khóa
                              : null,
                        ),
                      );
                    },
                  )
                ],
              ),
            ),
    );
  }
}

