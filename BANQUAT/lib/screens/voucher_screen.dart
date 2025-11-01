import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';

class VoucherScreen extends StatefulWidget {
  const VoucherScreen({super.key});

  @override
  State<VoucherScreen> createState() => _VoucherScreenState();
}

class _VoucherScreenState extends State<VoucherScreen> {
  final _formKey = GlobalKey<FormState>();
  final _codeController = TextEditingController();
  final _discountController = TextEditingController();
  final DatabaseReference _vouchersRef =
      FirebaseDatabase.instance.ref('vouchers');

  void _createVoucher() async {
    if (_formKey.currentState!.validate()) {
      final code = _codeController.text.toUpperCase();
      final discount = int.tryParse(_discountController.text);

      if (discount == null) return;

      EasyLoading.show(status: 'Đang tạo...');
      try {
        final snapshot = await _vouchersRef.child(code).get();
        if (snapshot.exists) {
          throw Exception('Mã voucher này đã tồn tại!');
        }

        await _vouchersRef.child(code).set({
          'discount': discount,
        });

        final user = FirebaseAuth.instance.currentUser;
        if (user != null && user.email != null) {
          final adminName = user.email!.split('@')[0];
          final notificationMessage =
              'Voucher "$code" (-$discount%) vừa được tạo bởi $adminName.';
          final notificationRef =
              FirebaseDatabase.instance.ref('notifications').push();
          await notificationRef.set({
            'message': notificationMessage,
            'timestamp': DateTime.now().toIso8601String(),
            'type': 'new_voucher', // Thêm loại thông báo
          });
        }

        EasyLoading.showSuccess('Tạo thành công!');
        _codeController.clear();
        _discountController.clear();
        FocusScope.of(context).unfocus();
      } catch (e) {
        EasyLoading.showError(e.toString());
      } finally {
        EasyLoading.dismiss();
      }
    }
  }

  // SỬA Ở ĐÂY: Thêm logic gửi thông báo khi xóa
  void _deleteVoucher(String code) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Bạn chắc chứ?'),
        content: Text('Bạn có muốn xóa voucher "$code" không?'),
        actions: [
          TextButton(
            child: const Text('Không'),
            onPressed: () => Navigator.of(ctx).pop(false),
          ),
          TextButton(
            child: const Text('Có'),
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _vouchersRef.child(code).remove();

      // Gửi thông báo voucher không còn khả dụng
      final user = FirebaseAuth.instance.currentUser;
      final adminName = user?.email?.split('@')[0] ?? 'Một admin';
      final notificationMessage =
          'Voucher "$code" không còn khả dụng (đã được xóa bởi $adminName).';
      final notificationRef =
          FirebaseDatabase.instance.ref('notifications').push();
      await notificationRef.set({
        'message': notificationMessage,
        'timestamp': DateTime.now().toIso8601String(),
        'type': 'voucher_deleted', // Thêm loại thông báo đã xóa
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Quản lý Voucher'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Tạo Voucher Mới',
                          style: TextStyle(
                              fontSize: 18, fontWeight: FontWeight.bold)),
                      TextFormField(
                        controller: _codeController,
                        decoration:
                            const InputDecoration(labelText: 'Mã Voucher'),
                        textCapitalization: TextCapitalization.characters,
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Vui lòng nhập mã voucher.';
                          }
                          if (value.length < 6 || value.length > 14) {
                            return 'Mã phải từ 6 đến 14 ký tự.';
                          }
                          return null;
                        },
                      ),
                      TextFormField(
                        controller: _discountController,
                        decoration: const InputDecoration(
                            labelText: 'Mức giảm giá (%)'),
                        keyboardType: TextInputType.number,
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Vui lòng nhập mức giảm giá.';
                          }
                          final discount = int.tryParse(value);
                          if (discount == null ||
                              discount <= 0 ||
                              discount > 100) {
                            return 'Giảm giá phải là số từ 1 đến 100.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 20),
                      Center(
                        child: ElevatedButton(
                          onPressed: _createVoucher,
                          child: const Text('Tạo Voucher'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            const Text('Danh Sách Voucher',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            Expanded(
              child: StreamBuilder(
                stream: _vouchersRef.onValue,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (!snapshot.hasData ||
                      snapshot.data!.snapshot.value == null) {
                    return const Center(child: Text('Chưa có voucher nào.'));
                  }

                  final vouchers = snapshot.data!.snapshot.value as Map;
                  return ListView.builder(
                    itemCount: vouchers.length,
                    itemBuilder: (context, index) {
                      final code = vouchers.keys.elementAt(index);
                      final discount = vouchers[code]['discount'];
                      return Card(
                        child: ListTile(
                          title: Text(code,
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text('Giảm: $discount%'),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete, color: Colors.red),
                            onPressed: () => _deleteVoucher(code),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

