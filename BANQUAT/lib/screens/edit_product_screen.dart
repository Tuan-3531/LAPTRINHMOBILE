import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:image_picker/image_picker.dart';
import '../models/product.dart';

class EditProductScreen extends StatefulWidget {
  // Thêm biến để nhận sản phẩm cần sửa
  final Product? productToEdit;

  const EditProductScreen({super.key, this.productToEdit});

  @override
  _EditProductScreenState createState() => _EditProductScreenState();
}

class _EditProductScreenState extends State<EditProductScreen> {
  final _formKey = GlobalKey<FormState>();
  var _editedProduct = Product(
    id: '',
    title: '',
    description: '',
    price: 0,
    imageUrl: '',
  );

  var _initialValues = {
    'title': '',
    'description': '',
    'price': '',
  };

  File? _pickedImage;
  String? _base64Image;
  bool _isEditing = false;

  @override
  void initState() {
    super.initState();
    // Nếu có sản phẩm được truyền vào, ta đang ở chế độ sửa
    if (widget.productToEdit != null) {
      _isEditing = true;
      _editedProduct = widget.productToEdit!;
      _initialValues = {
        'title': _editedProduct.title,
        'description': _editedProduct.description,
        'price': _editedProduct.price.toString(),
      };
      _base64Image = _editedProduct.imageUrl; // Giữ lại ảnh cũ
    }
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final pickedImageFile = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 50,
      maxWidth: 600,
    );
    if (pickedImageFile == null) return;
    setState(() {
      _pickedImage = File(pickedImageFile.path);
    });
    final bytes = await pickedImageFile.readAsBytes();
    _base64Image = base64Encode(bytes);
  }

  Future<void> _saveForm() async {
    final isValid = _formKey.currentState!.validate();
    if (!isValid || _base64Image == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Vui lòng điền đủ thông tin và chọn ảnh.')),
      );
      return;
    }
    _formKey.currentState!.save();
    EasyLoading.show(status: 'Đang lưu...');

    try {
      final productData = {
        'title': _editedProduct.title,
        'description': _editedProduct.description,
        'price': _editedProduct.price,
        'imageUrl': _base64Image,
      };

      // Kiểm tra xem đang thêm mới hay cập nhật
      if (_isEditing) {
        // Cập nhật sản phẩm đã có
        await FirebaseDatabase.instance
            .ref('products/${_editedProduct.id}')
            .update(productData);
      } else {
        // Thêm sản phẩm mới
        final newProductRef =
            FirebaseDatabase.instance.ref().child('products').push();
        await newProductRef.set(productData);
      }
      EasyLoading.dismiss();
      Navigator.of(context).pop();
    } catch (error) {
      EasyLoading.dismiss();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã có lỗi xảy ra!')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        // Thay đổi tiêu đề tùy theo chế độ
        title: Text(_isEditing ? 'Sửa sản phẩm' : 'Thêm sản phẩm mới'),
        actions: <Widget>[
          IconButton(
            icon: const Icon(Icons.save),
            onPressed: _saveForm,
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: ListView(
            children: <Widget>[
              TextFormField(
                initialValue: _initialValues['title'],
                decoration: const InputDecoration(labelText: 'Tên sản phẩm'),
                textInputAction: TextInputAction.next,
                validator: (value) =>
                    value!.isEmpty ? 'Vui lòng nhập tên sản phẩm.' : null,
                onSaved: (value) {
                  _editedProduct = Product(
                      id: _editedProduct.id,
                      title: value!,
                      description: _editedProduct.description,
                      price: _editedProduct.price,
                      imageUrl: _editedProduct.imageUrl);
                },
              ),
              TextFormField(
                initialValue: _initialValues['price'],
                decoration: const InputDecoration(labelText: 'Giá tiền (VND)'),
                textInputAction: TextInputAction.next,
                keyboardType: TextInputType.number,
                validator: (value) {
                  if (value!.isEmpty) return 'Vui lòng nhập giá.';
                  final price = double.tryParse(value.replaceAll(',', '.'));
                  if (price == null) return 'Vui lòng nhập số hợp lệ.';
                  if (price <= 0) return 'Giá phải lớn hơn 0.';
                  return null;
                },
                onSaved: (value) {
                  _editedProduct = Product(
                    id: _editedProduct.id,
                    title: _editedProduct.title,
                    description: _editedProduct.description,
                    price: double.parse(value!.replaceAll(',', '.')),
                    imageUrl: _editedProduct.imageUrl,
                  );
                },
              ),
              TextFormField(
                initialValue: _initialValues['description'],
                decoration: const InputDecoration(labelText: 'Mô tả'),
                maxLines: 3,
                keyboardType: TextInputType.multiline,
                onSaved: (value) {
                  _editedProduct = Product(
                    id: _editedProduct.id,
                    title: _editedProduct.title,
                    description: value!,
                    price: _editedProduct.price,
                    imageUrl: _editedProduct.imageUrl,
                  );
                },
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Container(
                    width: 100,
                    height: 100,
                    margin: const EdgeInsets.only(top: 8, right: 10),
                    decoration: BoxDecoration(
                      border: Border.all(width: 1, color: Colors.grey),
                    ),
                    alignment: Alignment.center,
                    // Hiển thị ảnh mới nếu có, nếu không thì hiển thị ảnh cũ
                    child: _pickedImage != null
                        ? Image.file(_pickedImage!, fit: BoxFit.cover)
                        : (_base64Image != null && _base64Image!.isNotEmpty)
                            ? Image.memory(base64Decode(_base64Image!))
                            : const Text('Chưa có ảnh',
                                textAlign: TextAlign.center),
                  ),
                  Expanded(
                    child: TextButton.icon(
                      icon: const Icon(Icons.image),
                      label: const Text('Chọn ảnh mới'),
                      onPressed: _pickImage,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

