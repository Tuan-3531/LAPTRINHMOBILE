import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
// import 'home_screen.dart'; // Import này không còn cần thiết

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  var _isLogin = true;
  String _userEmail = '';
  String _userPassword = '';
  // SỬA Ở ĐÂY: Thêm biến để quản lý trạng thái ẩn/hiện mật khẩu
  bool _isPasswordObscured = true;

  void _trySubmit() async {
    final isValid = _formKey.currentState!.validate();
    FocusScope.of(context).unfocus();

    if (isValid) {
      _formKey.currentState!.save();
      EasyLoading.show(status: 'Đang xử lý...');

      try {
        if (_isLogin) {
          await FirebaseAuth.instance.signInWithEmailAndPassword(
            email: _userEmail,
            password: _userPassword,
          );
        } else {
          final authResult =
              await FirebaseAuth.instance.createUserWithEmailAndPassword(
            email: _userEmail,
            password: _userPassword,
          );

          const adminEmails = [
            'admin1@gmail.com',
            'admin2@gmail.com',
            'admin3@gmail.com',
          ];

          String userRole = 'user';
          if (adminEmails.contains(_userEmail)) {
            userRole = 'admin';
          }

          await FirebaseDatabase.instance
              .ref('users/${authResult.user!.uid}')
              .set({
            'email': _userEmail,
            'role': userRole,
          });

          await FirebaseAuth.instance.signOut();

          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Tạo tài khoản thành công! Vui lòng đăng nhập.'),
                backgroundColor: Colors.green,
              ),
            );
            setState(() {
              _isLogin = true;
            });
          }
        }
      } on FirebaseAuthException catch (err) {
        var message = 'Đã có lỗi xảy ra.';
        if (err.message != null) {
          message = err.message!;
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(message),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      } finally {
        EasyLoading.dismiss();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).primaryColor,
      body: Center(
        child: SingleChildScrollView(
          child: Card(
            margin: const EdgeInsets.all(20),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    TextFormField(
                      key: const ValueKey('email'),
                      validator: (value) {
                        if (value == null || !value.contains('@')) {
                          return 'Vui lòng nhập email hợp lệ.';
                        }
                        return null;
                      },
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(labelText: 'Email'),
                      onSaved: (value) {
                        _userEmail = value!;
                      },
                    ),
                    TextFormField(
                      key: const ValueKey('password'),
                      validator: (value) {
                        if (value == null || value.length < 6) {
                          return 'Mật khẩu phải có ít nhất 6 ký tự.';
                        }
                        return null;
                      },
                      // SỬA Ở ĐÂY: Cập nhật decoration
                      decoration: InputDecoration(
                        labelText: 'Mật khẩu',
                        // Thêm icon để xem mật khẩu
                        suffixIcon: IconButton(
                          icon: Icon(
                            _isPasswordObscured
                                ? Icons.visibility
                                : Icons.visibility_off,
                          ),
                          onPressed: () {
                            setState(() {
                              _isPasswordObscured = !_isPasswordObscured;
                            });
                          },
                        ),
                      ),
                      // SỬA Ở ĐÂY: Sử dụng biến trạng thái
                      obscureText: _isPasswordObscured,
                      onSaved: (value) {
                        _userPassword = value!;
                      },
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: _trySubmit,
                      child: Text(_isLogin ? 'Đăng nhập' : 'Đăng ký'),
                    ),
                    TextButton(
                      child: Text(_isLogin
                          ? 'Tạo tài khoản mới'
                          : 'Tôi đã có tài khoản'),
                      onPressed: () {
                        setState(() {
                          _isLogin = !_isLogin;
                        });
                      },
                    )
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

