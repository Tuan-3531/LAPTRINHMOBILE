import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:image_picker/image_picker.dart';
import '../models/product.dart';
import '../providers/cart_provider.dart';
import 'full_screen_image_viewer.dart';

// Enum để quản lý các loại đánh giá
enum ProductRating { good, ok, bad }

// Hàm xử lý ảnh trên luồng nền
String _encodeImageInBackground(Uint8List imageBytes) {
  return base64Encode(imageBytes);
}

class ProductDetailScreen extends StatefulWidget {
  final Product product;

  const ProductDetailScreen({super.key, required this.product});

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  final _commentController = TextEditingController();
  ProductRating? _selectedRating;
  bool _userHasReviewed = false;
  final _currentUser = FirebaseAuth.instance.currentUser;

  Uint8List? _pickedImageBytes;
  String? _base64Image;

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final pickedImageFile = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 40,
      maxWidth: 600,
    );
    if (pickedImageFile == null) return;
    final bytes = await pickedImageFile.readAsBytes();
    setState(() {
      _pickedImageBytes = bytes;
    });
    _base64Image = await compute(_encodeImageInBackground, bytes);
  }

  // Hàm gửi đánh giá và bình luận lên Firebase
  void _submitReview() async {
    if (_selectedRating == null) {
      EasyLoading.showInfo('Vui lòng chọn một đánh giá (Tốt, Khá tốt, ...).');
      return;
    }
    if (_currentUser == null) return;

    EasyLoading.show(status: 'Đang gửi...');
    try {
      await FirebaseDatabase.instance
          .ref('products/${widget.product.id}/ratings')
          .child(_currentUser!.uid)
          .set({
        'rating': _selectedRating!.name,
        'comment': _commentController.text,
        'imageUrl': _base64Image, // Sẽ là null nếu không có ảnh
        'userName': _currentUser!.email?.split('@')[0] ?? 'Người dùng',
        'timestamp': DateTime.now().toIso8601String(),
      });

      EasyLoading.showSuccess('Cảm ơn bạn đã đánh giá!');
      setState(() {
        _userHasReviewed = true;
      });
    } catch (e) {
      EasyLoading.showError('Đã có lỗi xảy ra.');
    }
  }

  // Helper widget để hiển thị một đánh giá
  Widget _buildReviewItem(Map<dynamic, dynamic> reviewData) {
    final rating = reviewData['rating'];
    IconData icon;
    Color color;
    switch (rating) {
      case 'good':
        icon = Icons.sentiment_very_satisfied;
        color = Colors.green;
        break;
      case 'ok':
        icon = Icons.sentiment_satisfied;
        color = Colors.amber;
        break;
      default:
        icon = Icons.sentiment_very_dissatisfied;
        color = Colors.red;
    }

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color),
                const SizedBox(width: 8),
                Text(
                  reviewData['userName'] ?? 'Ẩn danh',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                if (reviewData['timestamp'] != null)
                  Text(
                    DateFormat('dd/MM/yyyy')
                        .format(DateTime.parse(reviewData['timestamp'])),
                    style: const TextStyle(color: Colors.grey, fontSize: 12),
                  ),
              ],
            ),
            const Divider(),
            if (reviewData['comment'] != null && reviewData['comment'].isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8.0),
                child: Text(reviewData['comment']),
              ),
            if (reviewData['imageUrl'] != null)
              GestureDetector(
                onTap: () {
                  Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => FullScreenImageViewer(
                        imageBase64: reviewData['imageUrl']),
                  ));
                },
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.memory(
                    base64Decode(reviewData['imageUrl']),
                    height: 150,
                    width: double.infinity,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currencyFormatter =
        NumberFormat.currency(locale: 'vi_VN', symbol: 'đ');

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.product.title),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 20),
        child: Column(
          children: <Widget>[
            SizedBox(
              height: 300,
              width: double.infinity,
              child: Image.memory(
                base64Decode(widget.product.imageUrl),
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              currencyFormatter.format(widget.product.price),
              style: const TextStyle(
                color: Colors.grey,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            Container(
              padding: const EdgeInsets.all(16),
              width: double.infinity,
              child: Text(
                widget.product.description,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16, height: 1.5),
              ),
            ),
            ElevatedButton.icon(
              icon: const Icon(Icons.add_shopping_cart),
              label: const Text('Thêm vào giỏ hàng'),
              onPressed: () {
                Provider.of<CartProvider>(context, listen: false)
                    .addItem(widget.product);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content:
                        Text('Đã thêm "${widget.product.title}" vào giỏ hàng!'),
                    duration: const Duration(seconds: 2),
                  ),
                );
              },
            ),
            const Divider(height: 30, thickness: 1, indent: 16, endIndent: 16),
            const Text('Đánh giá sản phẩm',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8.0),
              child: StreamBuilder(
                stream: FirebaseDatabase.instance
                    .ref('products/${widget.product.id}/ratings')
                    .onValue,
                builder: (context, snapshot) {
                  int goodCount = 0, okCount = 0, badCount = 0;
                  bool hasUserReviewedThisBuild = false;

                  // SỬA LỖI Ở ĐÂY: Thêm kiểm tra snapshot an toàn hơn
                  if (snapshot.hasData &&
                      snapshot.data != null &&
                      snapshot.data!.snapshot.value != null &&
                      snapshot.data!.snapshot.value is Map) {
                    final ratingsData = snapshot.data!.snapshot.value as Map;
                    // Kiểm tra xem người dùng đã đánh giá theo định dạng mới (Map) chưa
                    if (_currentUser != null &&
                        ratingsData.containsKey(_currentUser!.uid) &&
                        ratingsData[_currentUser!.uid] is Map) {
                      hasUserReviewedThisBuild = true;
                    }
                    ratingsData.forEach((key, value) {
                      // Chỉ đếm các đánh giá có định dạng mới
                      if (value is Map && value.containsKey('rating')) {
                        if (value['rating'] == ProductRating.good.name) goodCount++;
                        if (value['rating'] == ProductRating.ok.name) okCount++;
                        if (value['rating'] == ProductRating.bad.name) badCount++;
                      }
                    });
                  }

                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted && _userHasReviewed != hasUserReviewedThisBuild) {
                      setState(() {
                        _userHasReviewed = hasUserReviewedThisBuild;
                      });
                    }
                  });

                  return Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      Chip(
                          avatar: const Icon(Icons.sentiment_very_satisfied,
                              color: Colors.green),
                          label: Text('Tốt ($goodCount)')),
                      Chip(
                          avatar: const Icon(Icons.sentiment_satisfied,
                              color: Colors.amber),
                          label: Text('Khá tốt ($okCount)')),
                      Chip(
                          avatar: const Icon(
                              Icons.sentiment_very_dissatisfied,
                              color: Colors.red),
                          label: Text('Không tốt ($badCount)')),
                    ],
                  );
                },
              ),
            ),
            const Divider(height: 20, indent: 16, endIndent: 16),
            if (!_userHasReviewed)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: Column(
                  children: [
                    const Text('Gửi đánh giá của bạn',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold)),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8.0),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          ChoiceChip(
                              label: const Text('Tốt'),
                              selected: _selectedRating == ProductRating.good,
                              onSelected: (s) => setState(
                                  () => _selectedRating = ProductRating.good)),
                          const SizedBox(width: 10),
                          ChoiceChip(
                              label: const Text('Khá tốt'),
                              selected: _selectedRating == ProductRating.ok,
                              onSelected: (s) => setState(
                                  () => _selectedRating = ProductRating.ok)),
                          const SizedBox(width: 10),
                          ChoiceChip(
                              label: const Text('Không tốt'),
                              selected: _selectedRating == ProductRating.bad,
                              onSelected: (s) => setState(
                                  () => _selectedRating = ProductRating.bad)),
                        ],
                      ),
                    ),
                    TextField(
                      controller: _commentController,
                      decoration: const InputDecoration(
                        labelText: 'Viết bình luận của bạn (tùy chọn)',
                        border: OutlineInputBorder(),
                      ),
                      maxLines: 3,
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Container(
                          width: 60,
                          height: 60,
                          decoration:
                              BoxDecoration(border: Border.all(color: Colors.grey)),
                          alignment: Alignment.center,
                          child: _pickedImageBytes != null
                              ? Image.memory(_pickedImageBytes!,
                                  fit: BoxFit.cover)
                              : const Icon(Icons.image, color: Colors.grey),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                            child: TextButton.icon(
                                onPressed: _pickImage,
                                icon: const Icon(Icons.attach_file),
                                label: const Text('Đính kèm ảnh'))),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ElevatedButton(
                      onPressed: _submitReview,
                      child: const Text('Gửi đánh giá'),
                    ),
                  ],
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: Chip(
                  backgroundColor: Colors.blue[100],
                  label: const Text('Cảm ơn, bạn đã đánh giá sản phẩm này.'),
                ),
              ),
            const Divider(height: 30, thickness: 1, indent: 16, endIndent: 16),
            const Text('Các bình luận khác',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            StreamBuilder(
              stream: FirebaseDatabase.instance
                  .ref('products/${widget.product.id}/ratings')
                  .onValue,
              builder: (context, snapshot) {
                // SỬA LỖI Ở ĐÂY: Thêm các bước kiểm tra an toàn hơn
                if (!snapshot.hasData ||
                    snapshot.data == null ||
                    snapshot.data!.snapshot.value == null ||
                    snapshot.data!.snapshot.value is! Map) {
                  return const Padding(
                    padding: EdgeInsets.all(20.0),
                    child: Text('Chưa có bình luận nào.'),
                  );
                }
                final ratingsData = snapshot.data!.snapshot.value as Map;
                
                // Lọc ra các đánh giá có định dạng mới (là Map)
                final reviews = ratingsData.entries
                    .where((entry) => entry.value is Map)
                    .toList();
                
                if (reviews.isEmpty) {
                     return const Padding(
                    padding: EdgeInsets.all(20.0),
                    child: Text('Chưa có bình luận nào.'),
                  );
                }

                // Sắp xếp để bình luận mới nhất lên đầu
                reviews.sort((a, b) {
                  final aTimestamp = a.value['timestamp'];
                  final bTimestamp = b.value['timestamp'];
                  if (aTimestamp == null || bTimestamp == null) return 0;
                  return DateTime.parse(bTimestamp)
                      .compareTo(DateTime.parse(aTimestamp));
                });

                return ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: reviews.length,
                    itemBuilder: (ctx, index) {
                      final reviewData = reviews[index].value as Map;
                      return _buildReviewItem(reviewData);
                    });
              },
            )
          ],
        ),
      ),
    );
  }
}

