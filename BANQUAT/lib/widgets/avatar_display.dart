import 'dart:convert';
import 'package:flutter/material.dart';

class AvatarDisplay extends StatelessWidget {
  final String avatarBase64;
  final String frameRank;
  final double radius;

  const AvatarDisplay({
    super.key,
    required this.avatarBase64,
    required this.frameRank,
    this.radius = 40.0,
  });

  // Hàm để lấy màu tương ứng với mỗi hạng khung
  Color _getFrameColor(String rank) {
    switch (rank) {
      case 'bronze':
        return const Color(0xffcd7f32); // Màu đồng
      case 'silver':
        return const Color(0xffc0c0c0); // Màu bạc
      case 'gold':
        return const Color(0xffffd700); // Màu vàng
      case 'diamond':
        return const Color(0xffb9f2ff); // Màu kim cương
      default:
        return Colors.transparent; // Mặc định không có khung
    }
  }

  @override
  Widget build(BuildContext context) {
    final frameColor = _getFrameColor(frameRank);

    return Container(
      padding: const EdgeInsets.all(3.0), // Đây là độ dày của khung viền
      decoration: BoxDecoration(
        color: frameColor,
        shape: BoxShape.circle,
        // Thêm hiệu ứng đổ bóng cho khung viền đẹp hơn
        boxShadow: [
          if (frameRank != 'none')
            BoxShadow(
              color: frameColor.withOpacity(0.7),
              blurRadius: 5.0,
              spreadRadius: 1.0,
            ),
        ],
      ),
      child: CircleAvatar(
        radius: radius,
        backgroundColor: Colors.grey[200],
        // Hiển thị ảnh nếu có, nếu không thì hiển thị icon người dùng mặc định
        backgroundImage: (avatarBase64.isNotEmpty)
            ? MemoryImage(base64Decode(avatarBase64))
            : null,
        child: (avatarBase64.isEmpty)
            ? Icon(Icons.person, size: radius, color: Colors.grey[800])
            : null,
      ),
    );
  }
}

