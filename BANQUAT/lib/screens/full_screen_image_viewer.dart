import 'dart:convert';
import 'package:flutter/material.dart';

class FullScreenImageViewer extends StatelessWidget {
  final String imageBase64;

  const FullScreenImageViewer({super.key, required this.imageBase64});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Center(
        // Dùng InteractiveViewer để cho phép người dùng phóng to/thu nhỏ ảnh
        child: InteractiveViewer(
          panEnabled: false, // Tắt chức năng kéo/di chuyển ảnh
          boundaryMargin: const EdgeInsets.all(20),
          minScale: 0.5,
          maxScale: 4,
          child: Image.memory(base64Decode(imageBase64)),
        ),
      ),
    );
  }
}

